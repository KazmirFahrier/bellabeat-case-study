# Fitabase Data Card

## Purpose

This repository uses public Fitbit records for an educational, retrospective behavioral analysis.
It does not contain Bellabeat customer data and should not be used for individual health decisions,
employee monitoring, clinical inference, or production personalization.

## Source snapshot

| Field | Value |
| --- | --- |
| Dataset | Fitabase Data 4.12.16 to 5.12.16 |
| Original record | Furberg, R., Brinton, J., Keating, M., and Ortiz, A. (2016). Crowd-sourced Fitbit datasets 03.12.2016-05.12.2016. Zenodo. [doi.org/10.5281/zenodo.53894](https://doi.org/10.5281/zenodo.53894) |
| Recruitment | Survey distributed through Amazon Mechanical Turk; consenting Fitbit users submitted their tracker data |
| License of the original record | Creative Commons Attribution 4.0 (CC BY 4.0) |
| Observed period | April 12 through May 12, 2016 |
| Programmatic source | Pinned third party GitHub mirror |
| Source commit | `2faf8db5f798d79b4400dd07f73c3116e53ff01d` |
| Archive SHA 256 | `763e2c130202ee4ee5fd389dfa8faf447414d66011fa7e97cf8e6b77d1593ac7` |
| Raw data in Git | No |

The exact URL and selected file digests are recorded in
[`../data/RAW_DATA_MANIFEST.csv`](../data/RAW_DATA_MANIFEST.csv). The pipeline rejects cached or
downloaded files whose digests do not match the manifest.

## Files used

1. `dailyActivity_merged.csv`
2. `sleepDay_merged.csv`
3. `hourlySteps_merged.csv`
4. `hourlyIntensities_merged.csv`
5. `hourlyCalories_merged.csv`
6. `weightLogInfo_merged.csv`

## Coverage

The source daily file contains 940 rows from 33 participants. The analysis uses the 835 full days.
It leaves out 72 days when the band was not worn, 29 last recorded days that stop partway, and 4 days
without calories. The source sleep file contains 413 rows, and three duplicate participant days are
consolidated.

Sleep covers 410 participant days and 24 participants, and 398 of the full days have a sleep record.
Weight covers 67 records and 8 participants. The primary sleep analysis uses the night after each
full day and requires five recorded nights, which leaves 17 participants and 376 nights.

Committed tables with one row per person use project labels (P01 to P33) in place of the source
identifiers. The labels keep the identifiers out of the repository. They do not add privacy beyond
that, because the source files are public.

## Known limitations

The original record says that respondents to a survey on Amazon Mechanical Turk submitted their data,
and that thirty eligible Fitbit users consented. The files used here hold 33 identifiers, and the
record does not explain the difference. It does not document participant demographics, device model
per person, geography, or health status. The sample is a group of volunteers, not a random sample.

Missing records may reflect nonwear, device capability, setup, syncing, manual entry, or personal
preference. Missingness must not be interpreted as a diagnosis or a stable behavioral trait. The
device counts a night as sedentary time unless it recorded that night as sleep, so sedentary minutes
are comparable only on days with a sleep record.

The authors published the data under CC BY 4.0, which asks users to credit them. A widely used Kaggle
copy labels the same data CC0. This repository follows the original record and gives credit. It does
not redistribute the raw files. The project MIT license covers authored code and documentation, not
third party data.

## Responsible interpretation

Report participant counts alongside observation counts. Use participant aware intervals for
repeated measures. Avoid causal language. Treat any marketing or product idea as a hypothesis that
requires a prospective user level experiment and privacy review.
