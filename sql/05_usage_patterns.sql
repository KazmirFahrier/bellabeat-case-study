-- Use two stage aggregation so every participant receives equal weight.

CREATE OR REPLACE VIEW vw_participant_weekday AS
SELECT
    activity.participant_id,
    dates.iso_day_number,
    dates.day_name,
    COUNT(*) AS days,
    AVG(activity.total_steps) AS avg_steps,
    AVG(activity.active_minutes) AS avg_active_minutes,
    AVG(activity.sedentary_hours_sleep_days) AS avg_sedentary_hours_sleep_days,
    AVG(activity.step_goal_achieved::INTEGER) AS step_goal_rate
FROM vw_participant_day AS activity
INNER JOIN dim_date AS dates ON activity.activity_date = dates.calendar_date
GROUP BY activity.participant_id, dates.iso_day_number, dates.day_name;

CREATE OR REPLACE VIEW vw_weekday_usage AS
SELECT
    day_name,
    iso_day_number,
    COUNT(*) AS participant_day_profiles,
    AVG(avg_steps) AS participant_weighted_steps,
    AVG(avg_active_minutes) AS participant_weighted_active_minutes,
    AVG(avg_sedentary_hours_sleep_days) AS participant_weighted_sedentary_hours_sleep_days,
    AVG(step_goal_rate) AS participant_weighted_goal_rate
FROM vw_participant_weekday
GROUP BY day_name, iso_day_number
ORDER BY iso_day_number;

CREATE OR REPLACE VIEW vw_participant_hour AS
SELECT
    participant_id,
    hour_of_day,
    COUNT(*) AS days,
    AVG(step_total) AS avg_steps,
    AVG(total_intensity) AS avg_intensity,
    AVG(calories) AS avg_calories
FROM fact_hourly_activity
WHERE in_hour_profile
GROUP BY participant_id, hour_of_day;

CREATE OR REPLACE VIEW vw_hourly_usage AS
SELECT
    participant_hour.hour_of_day,
    dim_hour.daypart,
    COUNT(*) AS participant_hour_profiles,
    AVG(participant_hour.avg_steps) AS participant_weighted_steps,
    AVG(participant_hour.avg_intensity) AS participant_weighted_intensity,
    AVG(participant_hour.avg_calories) AS participant_weighted_calories
FROM vw_participant_hour AS participant_hour
INNER JOIN dim_hour USING (hour_of_day)
GROUP BY participant_hour.hour_of_day, dim_hour.daypart
ORDER BY participant_hour.hour_of_day;

CREATE OR REPLACE VIEW vw_estimand_sensitivity AS
SELECT
    'Average daily steps' AS metric,
    (SELECT AVG(total_steps) FROM vw_participant_day) AS observation_weighted,
    (SELECT AVG(avg_steps) FROM participant_kpis) AS participant_weighted
UNION ALL
SELECT
    'Sedentary hours on days with a sleep record',
    (SELECT AVG(sedentary_hours_sleep_days) FROM vw_participant_day),
    (SELECT AVG(avg_sedentary_hours_sleep_days) FROM participant_kpis)
UNION ALL
SELECT
    '10k step day share',
    (SELECT AVG(step_goal_achieved::INTEGER) FROM vw_participant_day),
    (SELECT AVG(step_goal_rate) FROM participant_kpis);
