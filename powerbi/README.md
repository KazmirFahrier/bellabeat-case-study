# Power BI build package

This folder is a complete, reviewable Power BI build package. It contains 17 model ready CSV files, a report theme, reusable DAX measures, a three page layout specification, and an interactive browser prototype.

No `.pbix` binary is committed because Power BI Desktop is not available in this execution environment. A binary that could not be opened and tested would weaken reproducibility. The supplied assets let a reviewer rebuild the report in Power BI Desktop without reverse engineering the analysis.

## Build in Power BI Desktop

1. Run `Rscript R/run_all.R` from the repository root.
2. Open Power BI Desktop and choose Get data, then Text or CSV.
3. Import every CSV in `powerbi/data/` using the table name without the file extension.
4. Apply `theme.json` from View, Themes, Browse for themes.
5. Create the relationships below, then the measures from `measures.dax`.
6. Build the three pages in `DASHBOARD_SPEC.md`.
7. Confirm that Quality Gate Status returns PASS before publishing.

## Relationships

Set the one to many relationships to single direction, from the first table to the second. Power BI always filters one to one relationships in both directions.

| From | To | Key | Type |
|---|---|---|---|
| `participant_summary` | `participant_weekday` | `participant_id` | One to many |
| `participant_summary` | `participant_hour` | `participant_id` | One to many |
| `dim_weekday` | `participant_weekday` | `iso_day_number` | One to many |
| `dim_weekday` | `weekday_activity` | `iso_day_number` | One to one |
| `dim_hour` | `participant_hour` | `hour_of_day` | One to many |
| `dim_hour` | `hourly_activity` | `hour_of_day` | One to one |

Sort `dim_weekday[day_name]` by `iso_day_number`. The other tables need no relationship.

## What the tables contain

`participant_summary`, `participant_weekday`, and `participant_hour` hold one or more rows per person, under project labels (P01 to P33). They contain averages and never a source identifier or a dated record. A weekday average can rest on a single day when a person has only one full day of that kind; the `days` column shows this. Every other table is an aggregate over participants.

The measures and the page plan have not been run in Power BI Desktop. Check the cards against `executive_kpis` when you build the report.

## Refresh the preview image

`dashboard-preview.png` is a screenshot of `dashboard.html`. The pipeline does not refresh it. After the dashboard changes, run this from the repository root:

```bash
google-chrome --headless=new --hide-scrollbars --window-size=1425,891 \
  --screenshot=powerbi/dashboard-preview.png "file://$PWD/powerbi/dashboard.html"
```
