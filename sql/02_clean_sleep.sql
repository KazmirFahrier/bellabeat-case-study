-- Consolidate sleep and weight records and join the hourly source tables.

-- The source dates each night by the morning on which it ended.
CREATE OR REPLACE TABLE fact_daily_sleep AS
SELECT
    participants.participant_id,
    CAST(source.SleepDay AS DATE) AS sleep_date,
    AVG(CAST(source.TotalSleepRecords AS DOUBLE)) AS total_sleep_records,
    AVG(CAST(source.TotalMinutesAsleep AS DOUBLE)) AS total_minutes_asleep,
    AVG(CAST(source.TotalTimeInBed AS DOUBLE)) AS total_time_in_bed
FROM stg_sleep_day AS source
INNER JOIN dim_participant AS participants
    ON CAST(source.Id AS VARCHAR) = participants.source_id
WHERE source.SleepDay IS NOT NULL
GROUP BY participants.participant_id, CAST(source.SleepDay AS DATE)
ORDER BY participants.participant_id, sleep_date;

CREATE OR REPLACE TABLE fact_weight AS
SELECT
    participants.participant_id,
    CAST(source.Date AS DATE) AS weight_date,
    AVG(CAST(source.WeightKg AS DOUBLE)) AS weight_kg,
    AVG(CAST(source.BMI AS DOUBLE)) AS bmi
FROM stg_weight_log AS source
INNER JOIN dim_participant AS participants
    ON CAST(source.Id AS VARCHAR) = participants.source_id
WHERE source.Date IS NOT NULL
GROUP BY participants.participant_id, CAST(source.Date AS DATE)
ORDER BY participants.participant_id, weight_date;

-- Compare the two step counts the source gives for the same full day.
CREATE OR REPLACE TABLE daily_hourly_reconciliation AS
WITH hourly_days AS (
    SELECT
        participants.participant_id,
        CAST(source.ActivityHour AS DATE) AS activity_date,
        COUNT(*) AS hourly_rows,
        SUM(CAST(source.StepTotal AS DOUBLE)) AS hourly_steps
    FROM stg_hourly_steps AS source
    INNER JOIN dim_participant AS participants
        ON CAST(source.Id AS VARCHAR) = participants.source_id
    GROUP BY participants.participant_id, CAST(source.ActivityHour AS DATE)
)
SELECT
    activity.participant_id,
    activity.activity_date,
    activity.total_steps AS daily_steps,
    COALESCE(hourly_days.hourly_steps, 0) AS hourly_steps,
    COALESCE(hourly_days.hourly_rows, 0) AS hourly_rows,
    -- Tolerance: the hourly file may differ from the daily total by up to 10 percent.
    ABS(activity.total_steps - COALESCE(hourly_days.hourly_steps, 0))
        <= 0.10 * activity.total_steps AS reconciles
FROM fact_daily_activity AS activity
LEFT JOIN hourly_days USING (participant_id, activity_date)
ORDER BY activity.participant_id, activity.activity_date;

CREATE OR REPLACE TABLE fact_hourly_activity AS
WITH steps AS (
    SELECT Id, ActivityHour, CAST(StepTotal AS DOUBLE) AS step_total
    FROM stg_hourly_steps
), intensities AS (
    SELECT
        Id,
        ActivityHour,
        CAST(TotalIntensity AS DOUBLE) AS total_intensity,
        CAST(AverageIntensity AS DOUBLE) AS average_intensity
    FROM stg_hourly_intensities
), hourly_calories AS (
    SELECT Id, ActivityHour, CAST(Calories AS DOUBLE) AS calories
    FROM stg_hourly_calories
)
SELECT
    participants.participant_id,
    steps.ActivityHour AS activity_hour,
    EXTRACT('hour' FROM steps.ActivityHour)::INTEGER AS hour_of_day,
    steps.step_total,
    intensities.total_intensity,
    intensities.average_intensity,
    hourly_calories.calories,
    -- Hour profiles use full days whose hourly steps agree with the daily total.
    COALESCE(days.reconciles, false) AS in_hour_profile
FROM steps
INNER JOIN intensities USING (Id, ActivityHour)
INNER JOIN hourly_calories USING (Id, ActivityHour)
INNER JOIN dim_participant AS participants
    ON CAST(steps.Id AS VARCHAR) = participants.source_id
LEFT JOIN daily_hourly_reconciliation AS days
    ON participants.participant_id = days.participant_id
   AND CAST(steps.ActivityHour AS DATE) = days.activity_date
ORDER BY participants.participant_id, activity_hour;
