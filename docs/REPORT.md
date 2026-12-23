# Bellabeat Usage Intelligence: Participant Aware Evidence Report

**Author:** Kazmir Fahrier<br>
**Project type:** Portfolio product analytics project<br>
**Tools:** DuckDB SQL, R, tidyverse, ggplot2, Power BI model design, participant bootstrap, fixed effects<br>
**Study period:** April 12 through May 12, 2016

## Executive summary

This study evaluates public Fitbit usage data as a source of product hypotheses for a wellness
technology company. It deliberately avoids treating repeated daily records as independent users.
The principal results are participant weighted summaries, participant bootstrap intervals, and a
within participant activity and sleep analysis. DuckDB provides the typed analytical layer and
executable quality gates. Power BI ready tables provide a separate decision reporting layer.

The dataset supports descriptions of this sample, not claims about Bellabeat customers. The
participant weighted average is 8,062 daily steps with a 95% participant bootstrap interval from
6,980 to 9,176. On days with a sleep record, 24 participants average 13.1 sedentary hours, with an
interval from 12.1 to 14.3.

The most important result concerns sleep. A naive regression of 382 nights before the steps
estimates minus 0.088 sleep hours per additional 1,000 steps and produces an interval entirely below
zero. A participant fixed effects model estimates minus 0.066 hours, but its participant bootstrap
interval runs from minus 0.141 to 0.011. For the 376 nights after the steps, the same model estimates
0.014 hours, from minus 0.032 to 0.051. Once participant dependence is respected, the data does not
establish a reliable activity and sleep association for either night.

Version 3.1 corrects several numbers of the first published version, including the step average,
which was 7,556. Section 7 lists each correction with its evidence.

## 1. Business question

Which observed smart device usage patterns are strong enough to motivate Bellabeat product and
marketing experiments, and which apparent findings disappear under a participant aware analysis?

The decision standard is intentionally conservative:

1. Observed patterns may suggest a hypothesis.
2. Wide uncertainty lowers the evidence grade.
3. Product impact requires a prospective experiment.
4. Historical Fitbit users are not assumed to represent Bellabeat customers.

## 2. Data and provenance

The data comes from a survey distributed through Amazon Mechanical Turk between March 12 and May 12,
2016. Fitbit users who consented submitted their tracker records. The authors describe thirty
consenting users, while the files used here hold 33 identifiers (Furberg, Brinton, Keating, and
Ortiz, 2016, [doi.org/10.5281/zenodo.53894](https://doi.org/10.5281/zenodo.53894)).

The analysis uses six files from the public Fitabase archive: daily activity, daily sleep, three
hourly measures, and weight logs. The pipeline pins the third party mirror to Git commit
`2faf8db5f798d79b4400dd07f73c3116e53ff01d` and verifies the archive with SHA 256 digest
`763e2c130202ee4ee5fd389dfa8faf447414d66011fa7e97cf8e6b77d1593ac7`.

The source daily file contains 940 rows. Not every row is a day of normal wear, so each one gets a
status, and only full days enter the estimates:

| Day status | Days | Average steps | Used |
| --- | ---: | ---: | --- |
| Full day | 835 | 8,447 | Yes |
| Band not worn: calories, but no steps and no active minutes | 72 | 0 | No |
| Last recorded day, which stops partway | 29 | 4,372 | No |
| No calories recorded | 4 | 0 | No |

The hourly file confirms the rule. Every full day has 24 hourly rows, while 28 of the 29 excluded
last days have fewer than 24 and the other one has none.

Three duplicate sleep day records are consolidated to one participant day, leaving 410 sleep records.

| Coverage item | Count |
| --- | ---: |
| Full days of activity | 835 |
| Activity participants | 33 |
| Sleep records | 410 |
| Full days with a sleep record | 398 |
| Participants with any sleep record | 24 |
| Weight records | 67 |
| Participants with any weight record | 8 |
| Matched hourly observations | 22,099 |

The daily and hourly files do not always agree. On 17 of the 835 full days the hourly steps miss the
daily total by more than 10 percent, and on 7 of those the hourly file shows no steps at all. The
quality gate tracks this count, and the hour of day profile leaves those 17 days out.

Weight data is too sparse for a behavioral conclusion and is retained only for a coverage audit.
The source and responsible use details are documented in [`DATA_CARD.md`](DATA_CARD.md).

![Dataset coverage](../output/figures/01_dataset_coverage.png)

## 3. Analytical design

### Unit of evidence

Each participant contributes one mean to participant weighted summaries. A person with 31 logged
days therefore does not automatically receive more influence than a person with 20 logged days.

### Uncertainty

Two thousand bootstrap samples resample participants with replacement. The resulting percentile
intervals reflect variation across the observed participants. They do not cover recruitment bias,
measurement error, or the age of the data. Weekdays are compared as paired differences inside the
same person, with 20,000 resamples because one limit sits close to zero.

### Sedentary time

The device counts a night as sedentary time unless it also recorded that night as sleep. The same 21
people show 13.4 sedentary hours on days with a sleep record and 20.0 on days without one. Sedentary
time is therefore reported only for days with a sleep record.

### Activity and sleep estimands

A sleep record is dated by the morning on which it ended. The record with the same date as the steps
is the night before them, and the record of the next date is the night after. The night after answers
the product question, whether an active day is followed by longer sleep. The night before is kept for
comparison, because the first version of this report used it.

For each night, three models expose how the question changes:

1. The naive day level model treats matched days as independent.
2. The within participant model adds participant fixed effects and asks whether a person's
   higher step days differ from that same person's usual sleep.
3. The between participant model compares participant level means.

Only participants with at least five matched nights are used: 17 people and 376 nights for the night
after, 18 people and 382 nights for the night before. The within participant model is the primary analysis because it removes stable differences
between participants, though time varying confounding remains.

## 4. Findings

### Finding 1: activity tracking is broad, but cross domain coverage is selective

All 33 participants have activity records. Sleep records appear for 24 participants, while weight
records appear for only 8. The participant weighted share of full days with a sleep record is
45.0%, with a wide interval from 31.7% to 59.9%.

The gaps are not random. Of the 33 participants, 16 have a sleep record on at least half of their
full days, 8 on fewer than half, and 9 on none. Sleep results therefore describe the people who
chose to track sleep.

This is evidence about data availability, not motivation. Missing sleep and weight records may
reflect device capability, setup, adherence, manual entry, or user preference. A product team
should not label absent records as disengagement without first party instrumentation.

**Evidence grade:** moderate for coverage, low for behavioral explanation.

Of the 33 participants, 21 have at least 25 full days, 11 have between 11 and 24, and one has fewer.

![Engagement segments](../output/figures/02_engagement_segments.png)

### Finding 2: routine windows are visible, but ranks are not precise

Participant weighted activity is highest on Saturday at about 8,730 steps and lowest on Sunday at
about 7,430. Hourly steps peak near 6 PM at about 620.

Overlapping intervals cannot settle whether two days differ, because the same people appear in both.
The direct comparison takes each person's Saturday average minus the same person's average on
another day:

| Saturday compared with | Extra steps | 95% interval | People higher on Saturday |
| --- | ---: | ---: | ---: |
| Sunday | 1,300 | 134 to 2,522 | 19 of 32 |
| Friday | 1,072 | minus 283 to 2,380 | 21 of 32 |
| Wednesday | 648 | minus 536 to 1,853 | 21 of 32 |
| Monday | 645 | minus 726 to 2,052 | 17 of 32 |
| Thursday | 297 | minus 1,086 to 1,661 | 17 of 32 |
| Tuesday | 194 | minus 1,154 to 1,534 | 18 of 32 |

Only the Sunday difference has an interval above zero. Saturday was picked because it is the highest
day, and these are six comparisons, so even that one is a hint and not a finding. The order of the
other days should not be treated as real.

The actionable interpretation is narrower: midday and early evening are plausible candidate
windows for a notification experiment. Personal timing based on a user's own history is more
defensible than sending every user a message at 6 PM.

**Evidence grade:** moderate for the sample's time pattern, low for product impact.

![Participant weighted weekday activity](../output/figures/03_weekday_steps.png)
![Saturday compared with each other day](../output/figures/08_weekday_differences.png)
![Participant weighted hourly activity](../output/figures/04_hourly_steps.png)

### Finding 3: repeated days create false precision in the sleep analysis

| Night | Estimand | Hours per 1,000 steps | 95% interval | Participants |
| --- | --- | ---: | ---: | ---: |
| After the steps | Naive day level | minus 0.031 | minus 0.076 to 0.014 | 17 |
| After the steps | Within participant | 0.014 | minus 0.032 to 0.051 | 17 |
| After the steps | Between participant | minus 0.048 | minus 0.376 to 0.281 | 17 |
| Before the steps | Naive day level | minus 0.088 | minus 0.133 to minus 0.042 | 18 |
| Before the steps | Within participant | minus 0.066 | minus 0.141 to 0.011 | 18 |
| Before the steps | Between participant | minus 0.061 | minus 0.330 to 0.208 | 18 |

For the night before, the naive interval looks decisive because it treats 382 repeated days like
independent evidence. The participant aware intervals are wider and include zero. For the night
after, no model excludes zero, and the within participant estimate changes sign. The defensible
conclusion is that this sample does not identify a reliable activity and sleep association.

One person has a large say in these estimates. Participant P20 carries 20% of the weight for the
night before, and without that person the estimate moves from minus 0.066 to minus 0.027. For the
night after, leaving out any one person keeps the estimate between 0.005 and 0.025. The full table is
[`summary_sleep_leave_one_out.csv`](../data/processed/summary_sleep_leave_one_out.csv).

No causal interpretation is warranted. Work schedules, health, device wear, weekends, and sleep
logging behavior could all affect both steps and recorded sleep.

**Evidence grade:** low and inconclusive.

![Activity and sleep estimates](../output/figures/05_sleep_by_steps.png)

### Finding 4: participant weighting changes the size of the estimates

| Metric | Observation weighted | Participant weighted | Difference |
| --- | ---: | ---: | ---: |
| Average daily steps | 8,447 | 8,062 | minus 384 |
| Sedentary hours on days with a sleep record | 12.10 | 13.14 | 1.04 |
| Share of 10k step days | 36.2% | 32.8% | minus 3.4 percentage points |

People with more full days also walk more, so counting days instead of people raises the step
average. The sensitivity table makes the estimand explicit and prevents heavier loggers from
silently defining the result.

**Evidence grade:** moderate for this sample.

![Activity intensity mix](../output/figures/06_activity_mix.png)

## 5. Product experiment roadmap

The historical data cannot estimate product lift. It can narrow the hypotheses worth testing. All
three proposals are features of the Bellabeat app. The dashboard and the executive brief read the
same list from [`product_experiments.csv`](../data/processed/product_experiments.csv).

| Experiment | Hypothesis | Intervention | Primary metric | Guardrail |
| --- | --- | --- | --- | --- |
| Routine timed movement prompt | A prompt timed to a person's own routine increases meaningful movement | Personalized prompt in the Bellabeat app near each user's historically active midday or evening window | Incremental active minutes per user day | Prompt opt out rate |
| Weekly movement and recovery summary | A combined movement and recovery summary improves weekly engagement | Weekly summary in the Bellabeat app that pairs movement consistency with sleep logging | Four week retained weekly active users | Notification dismissals and sleep tracking opt outs |
| Opt in sleep tracking setup | A clear opt in setup increases sleep coverage without reducing trust | Sleep tracking setup in the Bellabeat app that explains privacy and asks for consent | Share of eligible nights with a sleep record | Consent abandonment and feature disablement |

All three should be randomized at the user level. Sample size should be powered using current
Bellabeat baseline variance and a prespecified minimum meaningful effect, not the 2016 Fitbit
sample.

## 6. Limitations

1. The sample contains only 33 participants and is not documented as representative.
2. The data is from 2016 and may not describe current devices or customers.
3. Participants volunteered through an Amazon Mechanical Turk survey. Demographics, geography,
   health, and device model are unavailable.
4. Sleep logging is selective, and the primary sleep analysis includes only 17 participants.
5. Fixed effects remove stable participant differences but not time varying confounding.
6. Bootstrap intervals reflect the observed participant sample, not all sources of uncertainty.
7. The archive is obtained from a pinned third party mirror because the original hosted download
   is not used programmatically.
8. A full day still depends on the device. A day with only a few hours of wear counts as full,
   because the files used here have no direct measure of wear time.
9. Sedentary time describes the 24 people who recorded sleep, not all 33.

## 7. Corrections in version 3.1

| Topic | First version | Version 3.1 | Reason |
| --- | --- | --- | --- |
| Days used | 936 | 835 | 72 days had no steps and no active minutes, and each person's last day stops partway |
| Average daily steps | 7,556 (6,413 to 8,718) | 8,062 (6,980 to 9,176) | Follows from the day rule |
| Share of 10k step days | 31.1% | 32.8% | Follows from the day rule |
| People with at least 25 usable days | 29 | 21 | Follows from the day rule |
| Order of weekdays | Thursday sixth | Thursday third | May 12, the last day for many participants, was a Thursday |
| Sedentary hours | 16.63, all days | 13.1, days with a sleep record | The first number mixed sitting with sleeping |
| Sleep association | Night before only | Night after and night before | Records are dated by the morning they ended |
| Weekday comparison | Overlapping intervals | Paired differences | The same people appear in both days |
| Recruitment | Described as unavailable | Mechanical Turk survey | Stated in the original data record |
| Recommendations | One list here, another in the brief and dashboard | One list everywhere | All documents read the same table |

The step average under each version of the day rule is in
[`summary_day_rule_comparison.csv`](../data/processed/summary_day_rule_comparison.csv).

## 8. Reproduction

Run `Rscript tests/test_pipeline.R`. The command verifies the source files, rebuilds every summary
and figure, checks the central scientific assertions, and compares the numbers in this report with
the generated tables. GitHub Actions runs the same workflow on every pull request.

The central contribution of this study is not a marketing slogan. It is a disciplined boundary
between what the historical data shows, what remains uncertain, and what a product team should
test next.
