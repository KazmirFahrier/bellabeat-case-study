-- Load the verified source files and create conformed dimensions.
-- Date formats are stated, not guessed, so a file in another format stops the build.

CREATE OR REPLACE TABLE stg_daily_activity AS
SELECT *
FROM read_csv(
    'data/raw/dailyActivity_merged.csv',
    header = true,
    types = {'ActivityDate': 'DATE'},
    dateformat = '%m/%d/%Y'
);

CREATE OR REPLACE TABLE stg_sleep_day AS
SELECT *
FROM read_csv(
    'data/raw/sleepDay_merged.csv',
    header = true,
    types = {'SleepDay': 'TIMESTAMP'},
    timestampformat = '%m/%d/%Y %I:%M:%S %p'
);

CREATE OR REPLACE TABLE stg_hourly_steps AS
SELECT *
FROM read_csv(
    'data/raw/hourlySteps_merged.csv',
    header = true,
    types = {'ActivityHour': 'TIMESTAMP'},
    timestampformat = '%m/%d/%Y %I:%M:%S %p'
);

CREATE OR REPLACE TABLE stg_hourly_intensities AS
SELECT *
FROM read_csv(
    'data/raw/hourlyIntensities_merged.csv',
    header = true,
    types = {'ActivityHour': 'TIMESTAMP'},
    timestampformat = '%m/%d/%Y %I:%M:%S %p'
);

CREATE OR REPLACE TABLE stg_hourly_calories AS
SELECT *
FROM read_csv(
    'data/raw/hourlyCalories_merged.csv',
    header = true,
    types = {'ActivityHour': 'TIMESTAMP'},
    timestampformat = '%m/%d/%Y %I:%M:%S %p'
);

CREATE OR REPLACE TABLE stg_weight_log AS
SELECT *
FROM read_csv(
    'data/raw/weightLogInfo_merged.csv',
    header = true,
    types = {'Date': 'TIMESTAMP'},
    timestampformat = '%m/%d/%Y %I:%M:%S %p'
);

-- Every table after this point carries the project label (P01, P02, ...).
-- The source identifier stays in the local warehouse and is never exported.
CREATE OR REPLACE TABLE dim_participant AS
WITH source_participants AS (
    SELECT DISTINCT CAST(Id AS VARCHAR) AS source_id
    FROM (
        SELECT Id FROM stg_daily_activity
        UNION ALL
        SELECT Id FROM stg_sleep_day
        UNION ALL
        SELECT Id FROM stg_weight_log
        UNION ALL
        SELECT Id FROM stg_hourly_steps
    )
    WHERE Id IS NOT NULL
)
SELECT
    'P' || lpad(CAST(ROW_NUMBER() OVER (ORDER BY source_id) AS VARCHAR), 2, '0') AS participant_id,
    source_id
FROM source_participants
ORDER BY participant_id;

CREATE OR REPLACE TABLE dim_date AS
WITH date_bounds AS (
    SELECT
        MIN(ActivityDate) AS start_date,
        MAX(ActivityDate) AS end_date
    FROM stg_daily_activity
)
SELECT
    CAST(calendar_date AS DATE) AS calendar_date,
    dayname(calendar_date) AS day_name,
    isodow(calendar_date) AS iso_day_number,
    isodow(calendar_date) IN (6, 7) AS is_weekend
FROM date_bounds,
LATERAL generate_series(start_date, end_date, INTERVAL 1 DAY) AS dates(calendar_date)
ORDER BY calendar_date;

CREATE OR REPLACE VIEW dim_weekday AS
SELECT DISTINCT iso_day_number, day_name, is_weekend
FROM dim_date
ORDER BY iso_day_number;

CREATE OR REPLACE TABLE dim_hour AS
SELECT
    hour_of_day,
    CASE
        WHEN hour_of_day < 6 THEN 'Overnight'
        WHEN hour_of_day < 12 THEN 'Morning'
        WHEN hour_of_day < 17 THEN 'Afternoon'
        WHEN hour_of_day < 21 THEN 'Evening'
        ELSE 'Night'
    END AS daypart
FROM generate_series(0, 23) AS hours(hour_of_day);
