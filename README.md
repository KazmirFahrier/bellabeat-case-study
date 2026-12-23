# Bellabeat Usage Intelligence

[![CI](https://github.com/KazmirFahrier/bellabeat-case-study/actions/workflows/ci.yml/badge.svg)](https://github.com/KazmirFahrier/bellabeat-case-study/actions/workflows/ci.yml)
![R](https://img.shields.io/badge/R-analysis-276DC3)
![SQL](https://img.shields.io/badge/SQL-DuckDB-0F766E)
![Power BI](https://img.shields.io/badge/Power%20BI-build%20package-F2C811)

An evidence led product analytics project that turns public wearable data into reproducible usage insights, visible quality controls, and testable product recommendations.

![Bellabeat dashboard preview](powerbi/dashboard-preview.png)

## Headline findings

| Finding | Decision value |
|---|---|
| Participant weighted daily steps are **8,062**, with a 95% interval from **6,980 to 9,176** | Establishes an honest sample baseline without letting frequent loggers dominate |
| Activity peaks on **Saturday** and near **18:00**; the same people walk 1,300 more steps on Saturday than on Sunday (134 to 2,522) | Identifies candidate timing windows for randomized prompt tests |
| The within participant sleep estimate is **inconclusive** for the night after the steps and for the night before, because both intervals include zero | Prevents a misleading causal claim from the naive day level model |

The analysis describes a small historical convenience sample. It does not claim to represent Bellabeat customers or prove that product interventions will change behavior. All three recommended experiments are features of the Bellabeat app.

## Corrections in version 3.1

A review against the raw files found days and definitions that the previous version (version 3, August 2026) got wrong. The conclusions stand, but several numbers moved.

| What was wrong | Version 3 | Version 3.1 |
|---|---:|---:|
| Days when the band was not worn, and each person's last day, which stops partway, counted as normal days | 936 days, 7,556 steps | 835 full days, 8,062 steps |
| People with at least 25 usable days | 29 of 33 | 21 of 33 |
| Without a sleep record the device counts the night as sedentary time | 16.63 sedentary hours, all days | 13.1 hours, days with a sleep record (24 people) |
| Sleep was matched only to the night before the steps | minus 0.058 hours per 1,000 steps | 0.014 for the night after, minus 0.066 for the night before |
| Weekdays were compared through overlapping intervals | No direct comparison | Paired differences inside the same person |

The [full report](docs/REPORT.md) shows the evidence for each correction. `data/processed/summary_day_rule_comparison.csv` keeps the earlier rule beside the new one, so the change can be checked.

## Review the work

| Deliverable | Purpose |
|---|---|
| [Interactive dashboard prototype](powerbi/dashboard.html) | Three report pages for executive results, usage patterns, and evidence |
| [Power BI build package](powerbi/README.md) | Import tables, DAX measures, theme, Power Query pattern, and page specification |
| [Executive brief](docs/EXECUTIVE_BRIEF.pdf) | One page decision summary |
| [SQL analysis](sql/00_schema.sql) | Entry point for the DuckDB warehouse and conformed dimensions |
| [Full report](docs/REPORT.md) | Methods, findings, evidence grades, and experiment roadmap |
| [Data model](docs/DATA_MODEL.md) | Grain, keys, relationships, and analytical layers |
| [Data dictionary](docs/DATA_DICTIONARY.md) | Field definitions, types, null rules, and reporting outputs |
| [Data card](docs/DATA_CARD.md) | Provenance, scope, and responsible use |

## Analytical architecture

```mermaid
flowchart LR
    A[Verified Fitabase CSV files] --> B[DuckDB SQL warehouse]
    B --> C[Executable quality gates]
    B --> D[R participant aware inference]
    C --> E[Power BI import model]
    D --> E
    D --> F[Research report and figures]
    E --> G[Three page dashboard]
```

DuckDB owns ingestion, typing, duplicate handling, joins, business rules, quality checks, and reusable reporting views. R owns participant weighted inference, clustered uncertainty, sensitivity analysis, and figures. Power BI receives compact summary tables and documented measures.

## Why the statistical design matters

Daily records are repeated measurements, not independent people. The default estimates first summarize each participant, then average those profiles. Confidence intervals resample participants. The sleep analysis separately estimates naive day level, within participant, and between participant associations.

This design changes the conclusion. Matched to the night before the steps, the naive model reports a precise negative activity and sleep association. After controlling for participant baselines and resampling participants, the interval crosses zero. Matched to the night after, which is the question a product team would ask, the within participant estimate is close to zero.

## Reproduce everything

Requirements are R 4.2 or newer, Python 3.11 or newer, and internet access for the first source download.

```bash
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
Rscript -e 'install.packages(c("digest", "here", "lubridate", "scales", "tidyverse"), repos = "https://packagemanager.posit.co/cran/2026-08-20")'
Rscript tests/test_pipeline.R
```

Python packages are pinned in `requirements.txt`. R packages are pinned by date: the command above and the CI workflow both install from the same CRAN snapshot.

The workflow performs the following work:

1. Downloads a source pinned to an immutable Git commit.
2. Verifies the archive and selected CSV files with SHA 256 digests.
3. Builds the local DuckDB warehouse and enforces all SQL quality checks.
4. Runs descriptive analysis, participant inference, bootstrap intervals, and sensitivity checks in R.
5. Exports Power BI tables, rebuilds the dashboard prototype, and creates the executive brief.
6. Tests the R helper functions, proves that the quality checks can fail, and runs scientific assertions for source counts, estimates, uncertainty, and deliverables.
7. Checks that the numbers written in this page and in the report match the generated tables.

Raw source files and the local DuckDB database remain outside Git. Reviewable summary outputs are committed. Some of them hold one row per person, under project labels (P01 to P33) in place of the source identifiers.

## Repository map

```text
sql/                              DuckDB schema, facts, checks, KPIs, and dashboard views
R/                                Analysis, inference, figures, and reporting exports
powerbi/data/                     Generated model ready summary tables and dimensions
powerbi/measures.dax              Reusable report measures
powerbi/theme.json                Accessible report theme
powerbi/DASHBOARD_SPEC.md         Three page report specification
scripts/run_sql.py                Warehouse build and quality gate runner
scripts/build_dashboard.py        Portable dashboard prototype generator
scripts/generate_executive_brief.py  One page PDF generator
docs/                             Report, brief, data model, dictionary, and data card
tests/test_pipeline.R             Complete reproduction and scientific checks
tests/test_helpers.R              Unit tests for the R helper functions
tests/test_quality_gate.py        Proof that broken source files stop the build
tests/test_artifacts.py           Checks of the reports, dashboard, and import tables
.github/workflows/ci.yml          Automated Linux reproduction
```

## Power BI note

The repository provides a complete Power BI Desktop import package but does not claim that an untested `.pbix` binary was produced in this environment. Build instructions are in [powerbi/README.md](powerbi/README.md). The browser prototype uses the same generated data and mirrors the intended three page report.

## Scope

The source holds 940 daily records from 33 participants between April 12 and May 12, 2016. The analysis uses the 835 full days: 72 days without wear, 29 last days that stop partway, and 4 days without calories are left out. Sleep covers 24 participants and weight covers 8. The primary within participant sleep analysis uses 17 participants with at least five recorded nights after their full days. Demographics, device adherence, and current customer behavior are unavailable. The data authors describe recruitment only as a survey distributed through Amazon Mechanical Turk.

## License

Project code and authored documentation are MIT licensed. External Fitabase data is not redistributed here. Its authors published it under CC BY 4.0: Furberg, R., Brinton, J., Keating, M., and Ortiz, A. (2016), Crowd-sourced Fitbit datasets 03.12.2016-05.12.2016, Zenodo, [doi.org/10.5281/zenodo.53894](https://doi.org/10.5281/zenodo.53894).
