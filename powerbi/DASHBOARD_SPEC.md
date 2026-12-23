# Dashboard specification

## Page 1: Executive Overview

Purpose: answer what happened, how much confidence to place in it, and what Bellabeat should test next.

Top row cards:

1. Participant Count
2. Participant Weighted Daily Steps
3. Sedentary Hours on Sleep Days, labeled with its 24 participants
4. 10K Step Day Share

Visuals:

1. Participant weighted steps by weekday with confidence intervals
2. Participant weighted steps by hour
3. Dataset coverage by source
4. Recommendation panel with the three experiments from `product_experiments`

Required annotation: estimates describe this convenience sample from April 12 to May 12, 2016. They do not establish causal effects or population benchmarks.

## Page 2: Usage Patterns

Purpose: show when activity occurs and how engagement differs across participants.

Slicers, and the visuals that respond to them:

| Slicer | Field | Filters |
|---|---|---|
| Engagement segment | `participant_summary[engagement_segment]` | Visuals 1, 2, 3, and 4 |
| Weekday | `dim_weekday[day_name]` | Visual 1 |
| Daypart | `dim_hour[daypart]` | Visual 2 |

Visuals:

1. Weekday steps, active minutes, sedentary hours, and goal rate, from `participant_weekday`. Turn the total row off: without a weekday, `Weekday Steps` averages all 226 person and weekday rows and gives 8,117, not the headline 8,062
2. Hourly steps and intensity, from `participant_hour`
3. Participant full days versus average steps, from `participant_summary`
4. Engagement segment counts and average days logged, from `participant_summary`
5. Difference between the highest weekday and each other day, from `weekday_differences`

The participant weighted measure is the default. Confidence intervals come from `weekday_activity` and `hourly_activity`. They describe all participants, so hide them while a segment is selected. No table crosses weekday with hour, so the weekday slicer does not change the hourly visual.

## Page 3: Data Quality and Evidence

Purpose: make data limitations and analytical uncertainty visible.

Visuals:

1. Source days by status, from `day_status`
2. Executable SQL quality checks with actual and expected values
3. Participant coverage by dataset
4. Observation weighted versus participant weighted estimates
5. Sleep association estimates with confidence intervals, for the night after and the night before the steps
6. Business rule definitions, from `business_rules`

Use green only for passed checks. The within participant sleep estimates must be labeled inconclusive because both intervals include zero.

## Accessibility and interaction

Use the supplied theme. Keep a white canvas, dark slate text, and teal as the primary series color. Use coral for comparisons and amber for caution. Do not rely on color alone. Add explicit values, descriptive titles, and alt text to each visual.
