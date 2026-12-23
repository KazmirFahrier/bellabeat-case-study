-- Type every source day, label it, and keep the full days for analysis.
--
-- A full day has recorded calories, shows that the band was worn, and is not the
-- participant's last recorded day. The recording stops partway through the last day:
-- of the 29 days excluded for this reason, 28 have hourly rows for only part of the day
-- and one has none, while every full day has all 24 (checked in sql/03).

CREATE OR REPLACE TABLE daily_activity_audit AS
WITH typed AS (
    SELECT
        participants.participant_id,
        source.ActivityDate AS activity_date,
        CAST(source.TotalSteps AS DOUBLE) AS total_steps,
        CAST(source.TotalDistance AS DOUBLE) AS total_distance,
        CAST(source.Calories AS DOUBLE) AS calories,
        CAST(source.SedentaryMinutes AS DOUBLE) AS sedentary_minutes,
        CAST(source.LightlyActiveMinutes AS DOUBLE) AS lightly_active_minutes,
        CAST(source.FairlyActiveMinutes AS DOUBLE) AS fairly_active_minutes,
        CAST(source.VeryActiveMinutes AS DOUBLE) AS very_active_minutes,
        ROW_NUMBER() OVER (
            PARTITION BY participants.participant_id, source.ActivityDate
            ORDER BY source.Calories DESC, source.TotalSteps DESC
        ) AS duplicate_rank
    FROM stg_daily_activity AS source
    INNER JOIN dim_participant AS participants
        ON CAST(source.Id AS VARCHAR) = participants.source_id
), one_row_per_day AS (
    SELECT
        *,
        lightly_active_minutes + fairly_active_minutes + very_active_minutes AS active_minutes,
        MAX(activity_date) FILTER (WHERE calories > 0)
            OVER (PARTITION BY participant_id) AS last_recorded_date
    FROM typed
    WHERE duplicate_rank = 1
      AND activity_date IS NOT NULL
)
SELECT
    participant_id,
    activity_date,
    total_steps,
    total_distance,
    calories,
    sedentary_minutes,
    lightly_active_minutes,
    fairly_active_minutes,
    very_active_minutes,
    active_minutes,
    sedentary_minutes / 60.0 AS sedentary_hours,
    total_steps >= 10000 AS step_goal_achieved,
    CASE
        WHEN total_steps < 5000 THEN 'Under 5k'
        WHEN total_steps < 7500 THEN '5k-7.4k'
        WHEN total_steps < 10000 THEN '7.5k-9.9k'
        ELSE '10k+'
    END AS step_bucket,
    CASE
        WHEN calories <= 0 THEN 'No calories recorded'
        WHEN total_steps + active_minutes = 0 THEN 'Band not worn'
        WHEN activity_date = last_recorded_date THEN 'Last day, cut short'
        ELSE 'Full day'
    END AS day_status
FROM one_row_per_day
ORDER BY participant_id, activity_date;

CREATE OR REPLACE TABLE fact_daily_activity AS
SELECT * EXCLUDE (day_status)
FROM daily_activity_audit
WHERE day_status = 'Full day'
ORDER BY participant_id, activity_date;

CREATE OR REPLACE VIEW vw_day_status AS
SELECT
    day_status,
    COUNT(*) AS days,
    COUNT(DISTINCT participant_id) AS participants,
    AVG(total_steps) AS avg_steps,
    day_status = 'Full day' AS used_in_analysis
FROM daily_activity_audit
GROUP BY day_status
ORDER BY days DESC;
