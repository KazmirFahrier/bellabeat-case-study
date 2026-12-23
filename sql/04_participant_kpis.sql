-- Produce participant grain KPIs and reusable coverage views.

-- One row per participant and full day, with the matching sleep and weight records.
-- The device counts a night as sedentary time unless it also recorded that night as
-- sleep, so sedentary time is only comparable on days with a sleep record.
CREATE OR REPLACE VIEW vw_participant_day AS
SELECT
    activity.*,
    sleep.total_minutes_asleep,
    sleep.total_time_in_bed,
    sleep.sleep_date IS NOT NULL AS has_sleep_record,
    weight.weight_date IS NOT NULL AS has_weight_record,
    CASE WHEN sleep.sleep_date IS NOT NULL THEN activity.sedentary_hours END
        AS sedentary_hours_sleep_days
FROM fact_daily_activity AS activity
LEFT JOIN fact_daily_sleep AS sleep
    ON activity.participant_id = sleep.participant_id
   AND activity.activity_date = sleep.sleep_date
LEFT JOIN fact_weight AS weight
    ON activity.participant_id = weight.participant_id
   AND activity.activity_date = weight.weight_date;

CREATE OR REPLACE TABLE participant_kpis AS
SELECT
    participant_id,
    COUNT(*) AS activity_days,
    AVG(total_steps) AS avg_steps,
    AVG(active_minutes) AS avg_active_minutes,
    AVG(sedentary_hours_sleep_days) AS avg_sedentary_hours_sleep_days,
    AVG(step_goal_achieved::INTEGER) AS step_goal_rate,
    AVG(has_sleep_record::INTEGER) AS sleep_log_rate,
    AVG(has_weight_record::INTEGER) AS weight_log_rate,
    CASE
        WHEN COUNT(*) <= 10 THEN 'Low (1-10 days)'
        WHEN COUNT(*) <= 24 THEN 'Moderate (11-24 days)'
        ELSE 'High (25+ days)'
    END AS engagement_segment
FROM vw_participant_day
GROUP BY participant_id
ORDER BY participant_id;

CREATE OR REPLACE VIEW vw_dashboard_kpis AS
SELECT 1 AS display_order, 'Participants' AS metric, COUNT(*)::DOUBLE AS value,
       printf('%d', COUNT(*)) AS display_value, COUNT(*) AS participants
FROM participant_kpis
UNION ALL
SELECT 2, 'Participant weighted daily steps', AVG(avg_steps),
       printf('%,.0f', AVG(avg_steps)), COUNT(avg_steps)
FROM participant_kpis
UNION ALL
SELECT 3, 'Sedentary hours on days with a sleep record', AVG(avg_sedentary_hours_sleep_days),
       printf('%.1f', AVG(avg_sedentary_hours_sleep_days)), COUNT(avg_sedentary_hours_sleep_days)
FROM participant_kpis
UNION ALL
SELECT 4, 'Participant weighted 10k step day share', AVG(step_goal_rate),
       printf('%.1f%%', AVG(step_goal_rate) * 100), COUNT(step_goal_rate)
FROM participant_kpis
ORDER BY display_order;

CREATE OR REPLACE VIEW vw_coverage AS
SELECT 1 AS display_order, 'Daily activity' AS dataset, COUNT(DISTINCT participant_id) AS participants
FROM fact_daily_activity
UNION ALL
SELECT 2, 'Daily sleep', COUNT(DISTINCT participant_id)
FROM fact_daily_sleep
UNION ALL
SELECT 3, 'Weight log', COUNT(DISTINCT participant_id)
FROM fact_weight
UNION ALL
SELECT 4, 'Hourly activity', COUNT(DISTINCT participant_id)
FROM fact_hourly_activity
ORDER BY display_order;

CREATE OR REPLACE VIEW vw_engagement_segments AS
SELECT
    engagement_segment,
    COUNT(*) AS participants,
    AVG(activity_days) AS avg_days_logged
FROM participant_kpis
GROUP BY engagement_segment
ORDER BY MIN(activity_days);
