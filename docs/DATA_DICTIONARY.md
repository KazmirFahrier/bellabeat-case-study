# Data dictionary

## Dimensions

| Table | Field | Type | Definition | Null rule |
|---|---|---|---|---|
| `dim_participant` | `participant_id` | text | Project label, P01 to P33 | Never null |
| `dim_participant` | `source_id` | text | Identifier in the source files; kept in the local warehouse only | Never null |
| `dim_date` | `calendar_date` | date | Calendar date from April 12 to May 12, 2016 | Never null |
| `dim_date` | `day_name` | text | Full weekday name | Never null |
| `dim_date` | `iso_day_number` | integer | Monday equals 1 and Sunday equals 7 | Never null |
| `dim_date` | `is_weekend` | boolean | True for Saturday or Sunday | Never null |
| `dim_weekday` | `iso_day_number`, `day_name`, `is_weekend` | mixed | One row per weekday, taken from `dim_date` | Never null |
| `dim_hour` | `hour_of_day` | integer | Hour from 0 through 23 | Never null |
| `dim_hour` | `daypart` | text | Overnight, Morning, Afternoon, Evening, or Night | Never null |

## Day status

`daily_activity_audit` holds every source day once, with the activity fields below and a `day_status`. Only full days enter `fact_daily_activity`.

| `day_status` | Definition | Days |
|---|---|---:|
| Full day | Calories recorded, steps or active minutes above zero, and not the last recorded day | 835 |
| Band not worn | Calories recorded, but no steps and no active minutes | 72 |
| Last day, cut short | The participant's last day with recorded calories | 29 |
| No calories recorded | Calories equal zero | 4 |

A day that fits two rows takes the first one that applies in this order: no calories, band not worn, last day. Four last days without wear are therefore counted under band not worn.

## Daily activity fact

| Field | Type | Definition | Null rule |
|---|---|---|---|
| `participant_id` | text | Anonymous participant key | Never null |
| `activity_date` | date | Date of the activity record | Never null |
| `total_steps` | number | Total recorded steps | Nonnegative |
| `total_distance` | number | Total distance reported by the source | Nonnegative |
| `calories` | number | Daily calorie estimate | Greater than zero after quality filtering |
| `sedentary_minutes` | number | Recorded sedentary minutes; includes the night when sleep was not recorded | Nonnegative |
| `lightly_active_minutes` | number | Recorded lightly active minutes | Nonnegative |
| `fairly_active_minutes` | number | Recorded fairly active minutes | Nonnegative |
| `very_active_minutes` | number | Recorded very active minutes | Nonnegative |
| `active_minutes` | number | Sum of the three active minute fields | Derived, nonnegative |
| `sedentary_hours` | number | Sedentary minutes divided by 60 | Derived, nonnegative |
| `step_goal_achieved` | boolean | True when total steps are at least 10,000 | Never null |
| `step_bucket` | text | Under 5k, 5k to 7.4k, 7.5k to 9.9k, or 10k plus | Never null |

## Sleep and weight facts

| Table | Field | Type | Definition | Null rule |
|---|---|---|---|---|
| `fact_daily_sleep` | `sleep_date` | date | Date of the morning on which the sleep ended | Never null |
| `fact_daily_sleep` | `total_sleep_records` | number | Average source record count within a duplicated participant day | Never null |
| `fact_daily_sleep` | `total_minutes_asleep` | number | Logged minutes asleep | Never null |
| `fact_daily_sleep` | `total_time_in_bed` | number | Logged minutes in bed | Never null |
| `fact_weight` | `weight_date` | date | Date of the weight record | Never null |
| `fact_weight` | `weight_kg` | number | Weight in kilograms | Never null |
| `fact_weight` | `bmi` | number | Source body mass index | Never null |

Both facts also contain `participant_id`. Sleep duplicate participant days are consolidated. Weight remains sparse and is not used for recommendation claims.

## Hourly activity fact

| Field | Type | Definition | Null rule |
|---|---|---|---|
| `participant_id` | text | Anonymous participant key | Never null |
| `activity_hour` | timestamp | Start of the recorded hour | Never null |
| `hour_of_day` | integer | Hour from 0 through 23 | Never null |
| `step_total` | number | Steps recorded in the hour | Nonnegative |
| `total_intensity` | number | Total source intensity | Nonnegative |
| `average_intensity` | number | Average source intensity | Nonnegative |
| `calories` | number | Hourly calorie estimate | Nonnegative |
| `in_hour_profile` | boolean | True on full days whose hourly steps are within 10 percent of the daily total | Never null |

`daily_hourly_reconciliation` holds the comparison behind `in_hour_profile`: one row per full day with `daily_steps`, `hourly_steps`, `hourly_rows`, and `reconciles`.

## Participant KPI table

| Field | Type | Definition |
|---|---|---|
| `activity_days` | integer | Full days for the participant |
| `avg_steps` | number | Mean daily steps for the participant |
| `avg_active_minutes` | number | Mean active minutes for the participant |
| `avg_sedentary_hours_sleep_days` | number | Mean sedentary hours on days with a sleep record; empty for participants without one |
| `step_goal_rate` | percentage | Share of full days with at least 10,000 steps |
| `sleep_log_rate` | percentage | Share of full days joined to a sleep record |
| `weight_log_rate` | percentage | Share of full days joined to a weight record |
| `engagement_segment` | text | Low for 1 to 10 full days, Moderate for 11 to 24, High for at least 25 |

## Reporting outputs

The files in `powerbi/data/`:

| File | Grain | Use |
|---|---|---|
| `participant_summary.csv` | One row per participant label | Participant dimension and equal weight averages |
| `participant_weekday.csv` | One row per participant label and weekday | Weekday visuals that respond to slicers |
| `participant_hour.csv` | One row per participant label and hour | Hourly visuals that respond to slicers |
| `dim_weekday.csv` | One row per weekday | Weekday slicer and sort order |
| `dim_hour.csv` | One row per hour | Hour axis and daypart slicer |
| `executive_kpis.csv` | One row per metric | Executive cards |
| `weekday_activity.csv` | One row per weekday | Usage pattern visual with confidence intervals |
| `weekday_differences.csv` | One row per compared weekday | Paired difference between the highest day and each other day |
| `hourly_activity.csv` | One row per hour | Hourly usage visual with confidence intervals |
| `coverage.csv` | One row per dataset | Source coverage disclosure |
| `engagement_segments.csv` | One row per segment | Engagement distribution |
| `evidence.csv` | One row per night and sleep estimand | Association evidence and uncertainty |
| `sensitivity.csv` | One row per metric | Participant versus observation weighting |
| `data_quality.csv` | One row per SQL check | Executable data quality gate |
| `day_status.csv` | One row per day status | Which source days are used |
| `business_rules.csv` | One row per rule | Definitions shown on the evidence page |
| `product_experiments.csv` | One row per experiment | The one list of recommendations |

These files in `data/processed/` support the report:

| File | Grain | Use |
|---|---|---|
| `summary_day_rule_comparison.csv` | One row per version of the day rule | What the full day rule changes |
| `summary_sleep_leave_one_out.csv` | One row per night and participant left out | Influence of single participants on the sleep estimate |
| `summary_sleep_coverage_groups.csv` | One row per group | How unevenly participants record sleep |
