-- Publish business definitions and analyst facing dashboard views.

CREATE OR REPLACE VIEW vw_business_rules AS
SELECT * FROM (VALUES
    ('full_day', 'A day with recorded calories, with steps or active minutes, that is not the last recorded day', 'participant_id, activity_date', 'Other days are counted in the day status table and left out of every estimate'),
    ('participant_weighted_steps', 'Mean of each participant mean daily steps', 'participant_id', 'Equal participant weight'),
    ('sedentary_hours_sleep_days', 'Sedentary minutes divided by 60, on days with a sleep record', 'participant_id, activity_date', 'Without a sleep record the device counts the night as sedentary time'),
    ('step_goal_rate', 'Share of full days with at least 10,000 steps', 'participant_id', '10,000 is a reporting threshold, not a clinical target'),
    ('sleep_log_rate', 'Full days with a sleep record divided by full days', 'participant_id', 'Missing sleep is not labeled disengagement'),
    ('sleep_night', 'A sleep record is dated by the morning it ended', 'participant_id, sleep_date', 'The night after a day carries the next calendar date'),
    ('hour_profile', 'Hourly steps on full days that agree with the daily total', 'participant_id, hour_of_day', 'Tolerance is 10 percent of the daily total'),
    ('engagement_segment', 'Low: 1 to 10 full days; Moderate: 11 to 24; High: 25 or more', 'participant_id', 'Descriptive segmentation only')
) AS rules(metric_name, definition, grain, quality_rule);

CREATE OR REPLACE VIEW vw_dashboard_participant_summary AS
SELECT
    participant_id,
    activity_days,
    avg_steps,
    avg_active_minutes,
    avg_sedentary_hours_sleep_days,
    step_goal_rate,
    sleep_log_rate,
    weight_log_rate,
    engagement_segment
FROM participant_kpis;

CREATE OR REPLACE VIEW vw_dashboard_quality AS
SELECT check_name, actual_value, expected_value, passed, business_rule
FROM vw_quality_checks;
