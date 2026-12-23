-- Turn source expectations and business rules into executable quality checks.
-- Key checks run on the staging tables, because the curated tables are already
-- deduplicated and joined, so a key check on them could never fail.

CREATE OR REPLACE VIEW vw_quality_checks AS
WITH sleep_ranked AS (
    SELECT
        ROW_NUMBER() OVER (
            PARTITION BY Id, CAST(SleepDay AS DATE)
            ORDER BY TotalMinutesAsleep DESC
        ) AS duplicate_rank
    FROM stg_sleep_day
), checks AS (
    SELECT 'daily_source_rows' AS check_name, COUNT(*)::BIGINT AS actual_value, 940::BIGINT AS expected_value,
           'Source snapshot row count' AS business_rule
    FROM stg_daily_activity
    UNION ALL
    SELECT 'daily_duplicate_keys', (COUNT(*) - COUNT(DISTINCT (Id, ActivityDate)))::BIGINT, 0::BIGINT,
           'The source has one row per participant and activity date'
    FROM stg_daily_activity
    UNION ALL
    SELECT 'daily_full_days', COUNT(*)::BIGINT, 835::BIGINT,
           'Days used in the analysis: band worn and not the last recorded day'
    FROM fact_daily_activity
    UNION ALL
    SELECT 'daily_days_not_worn', COUNT(*)::BIGINT, 72::BIGINT,
           'Days with calories but no steps and no active minutes are excluded'
    FROM daily_activity_audit
    WHERE day_status = 'Band not worn'
    UNION ALL
    SELECT 'daily_last_days_cut_short', COUNT(*)::BIGINT, 29::BIGINT,
           'Each participant''s last recorded day is excluded'
    FROM daily_activity_audit
    WHERE day_status = 'Last day, cut short'
    UNION ALL
    SELECT 'daily_participants', COUNT(DISTINCT participant_id)::BIGINT, 33::BIGINT,
           'Verified source participant count'
    FROM fact_daily_activity
    UNION ALL
    SELECT 'full_days_without_24_hours', COUNT(*)::BIGINT, 0::BIGINT,
           'Every full day has 24 rows in the hourly file'
    FROM daily_hourly_reconciliation
    WHERE hourly_rows <> 24
    UNION ALL
    SELECT 'daily_hourly_step_gaps', COUNT(*)::BIGINT, 17::BIGINT,
           'Known full days whose hourly steps miss the daily total by more than 10 percent'
    FROM daily_hourly_reconciliation
    WHERE NOT reconciles
    UNION ALL
    SELECT 'sleep_source_rows', COUNT(*)::BIGINT, 413::BIGINT,
           'Source snapshot row count'
    FROM stg_sleep_day
    UNION ALL
    SELECT 'sleep_duplicate_rows', SUM(CASE WHEN duplicate_rank > 1 THEN 1 ELSE 0 END)::BIGINT, 3::BIGINT,
           'Duplicate participant days are consolidated'
    FROM sleep_ranked
    UNION ALL
    SELECT 'sleep_user_days', COUNT(*)::BIGINT, 410::BIGINT,
           'One row per participant and sleep date'
    FROM fact_daily_sleep
    UNION ALL
    SELECT 'sleep_participants', COUNT(DISTINCT participant_id)::BIGINT, 24::BIGINT,
           'Verified source participant count'
    FROM fact_daily_sleep
    UNION ALL
    SELECT 'weight_participants', COUNT(DISTINCT participant_id)::BIGINT, 8::BIGINT,
           'Sparse weight coverage is retained as a limitation'
    FROM fact_weight
    UNION ALL
    SELECT 'weight_user_days', COUNT(*)::BIGINT, 67::BIGINT,
           'Verified weight record count after daily consolidation'
    FROM fact_weight
    UNION ALL
    SELECT 'hourly_join_rows', COUNT(*)::BIGINT, 22099::BIGINT,
           'Hourly joins must preserve the verified row count'
    FROM fact_hourly_activity
    UNION ALL
    SELECT 'hourly_null_keys', COUNT(*)::BIGINT, 0::BIGINT,
           'Hourly participant and timestamp keys cannot be null in the source'
    FROM stg_hourly_steps
    WHERE Id IS NULL OR ActivityHour IS NULL
)
SELECT
    check_name,
    actual_value,
    expected_value,
    actual_value = expected_value AS passed,
    business_rule
FROM checks
ORDER BY check_name;
