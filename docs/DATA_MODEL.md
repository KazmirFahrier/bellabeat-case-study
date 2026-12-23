# Analytical data model

The project uses a layered model. DuckDB performs source ingestion, typing, duplicate handling, joins, quality gates, and reusable aggregations. R consumes curated facts for participant aware inference and confidence intervals. Power BI receives compact summary tables and dimensions for reporting.

```mermaid
flowchart LR
    A[Verified Fitabase CSV files] --> B[DuckDB staging tables]
    B --> C[Conformed dimensions]
    B --> D[Curated fact tables]
    C --> E[SQL quality checks and KPI views]
    D --> E
    D --> F[R participant aware inference]
    E --> G[Power BI import tables]
    F --> G
    G --> H[Executive, usage, and evidence pages]
```

## Core model

| Table | Grain | Primary key | Purpose |
|---|---|---|---|
| `dim_participant` | One row per participant | `participant_id` | Maps each source identifier to a project label, P01 to P33 |
| `dim_date` | One row per calendar date | `calendar_date` | Weekday and weekend attributes; `dim_weekday` is its weekday level view |
| `dim_hour` | One row per hour | `hour_of_day` | Daypart classification |
| `daily_activity_audit` | One participant and source day | `participant_id`, `activity_date` | Every source day with its status |
| `fact_daily_activity` | One participant and full day | `participant_id`, `activity_date` | Daily activity, sedentary time, and step goal status |
| `fact_daily_sleep` | One participant and sleep date | `participant_id`, `sleep_date` | Consolidated sleep duration and time in bed, dated by the morning |
| `fact_weight` | One participant and weight date | `participant_id`, `weight_date` | Sparse weight and BMI observations |
| `daily_hourly_reconciliation` | One participant and full day | `participant_id`, `activity_date` | Daily step total against the sum of the hourly steps |
| `fact_hourly_activity` | One participant and timestamp | `participant_id`, `activity_hour` | Joined steps, intensity, and calories |
| `participant_kpis` | One participant | `participant_id` | Equal weight participant metrics and engagement segment |

## Relationships

`dim_participant` replaces the source identifier with the project label while the facts are built, so no later table carries the source identifier. `dim_date` connects to the date column in each daily fact. `dim_hour` connects to `fact_hourly_activity.hour_of_day`. All joins are many to one from facts to dimensions with single direction filtering.

The Power BI files are reporting tables rather than another source of truth. Their values are generated from the SQL and R layers on every pipeline run. In the import model, `participant_summary` filters `participant_weekday` and `participant_hour`, `dim_weekday` filters `participant_weekday` and `weekday_activity`, and `dim_hour` filters `participant_hour` and `hourly_activity`. The remaining tables stand alone.

## Estimands

The default executive estimand gives each participant equal weight. This prevents participants with more logged days from dominating the result. Observation weighted alternatives remain available in `sensitivity.csv` for comparison.

Sedentary time is estimated only on days with a sleep record, because the device otherwise counts the night as sedentary time.

The sleep analysis looks at the night after the steps and, for comparison, the night before them. For each night it separates the naive day level association, the within participant association, and the between participant association. This distinction prevents repeated observations from being treated as independent evidence.
