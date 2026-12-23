# Participant aware inference, uncertainty, and sensitivity analysis.

library(here)
library(tidyverse)

daily <- readRDS(here("data", "processed", "daily_enriched.rds"))
daily_audit <- readRDS(here("data", "processed", "daily_audit.rds"))
hourly <- readRDS(here("data", "processed", "hourly_enriched.rds"))

bootstrap_iterations <- 2000
bootstrap_seed <- 20260819
# One limit of the weekday comparison sits close to zero, so it gets more resamples.
paired_iterations <- 20000

participant_daily <- daily |>
  group_by(id) |>
  summarise(
    days_logged = n(),
    avg_steps = mean(total_steps),
    avg_active_minutes = mean(active_minutes),
    avg_sedentary_hours_sleep_days = mean(sedentary_hours_sleep_days, na.rm = TRUE),
    step_goal_rate = mean(step_goal_achieved),
    sleep_log_rate = mean(sleep_logged),
    .groups = "drop"
  )

participant_metrics <- tribble(
  ~metric, ~column,
  "Average daily steps", "avg_steps",
  "Average active minutes", "avg_active_minutes",
  "Sedentary hours on days with a sleep record", "avg_sedentary_hours_sleep_days",
  "Share of days reaching 10k steps", "step_goal_rate",
  "Share of days with sleep logs", "sleep_log_rate"
) |>
  mutate(
    estimate = map_dbl(column, ~ mean(participant_daily[[.x]], na.rm = TRUE)),
    interval = map2(
      column,
      row_number(),
      ~ bootstrap_mean(
        participant_daily[[.x]],
        iterations = bootstrap_iterations,
        seed = bootstrap_seed + .y
      )
    ),
    ci_low = map_dbl(interval, "low"),
    ci_high = map_dbl(interval, "high"),
    participants = map_int(column, ~ sum(is.finite(participant_daily[[.x]])))
  ) |>
  select(-column, -interval)

# What each step of the full day rule changes. The first row is the rule used up to
# version 3 of this project.
day_rules <- list(
  "Calories above zero (rule up to version 3)" = filter(daily_audit, calories > 0),
  "Also exclude days when the band was not worn" =
    filter(daily_audit, calories > 0, total_steps + active_minutes > 0),
  "Also exclude each last day (full days)" = filter(daily_audit, day_status == "Full day")
)

day_rule_comparison <- imap_dfr(day_rules, function(days, rule) {
  people <- days |>
    group_by(id) |>
    summarise(
      days_logged = n(),
      avg_steps = mean(total_steps),
      step_goal_rate = mean(step_goal_achieved),
      .groups = "drop"
    )
  interval <- bootstrap_mean(
    people$avg_steps,
    iterations = bootstrap_iterations,
    seed = bootstrap_seed + 1
  )
  tibble(
    day_rule = rule,
    days = nrow(days),
    participants = nrow(people),
    participants_25_plus_days = sum(people$days_logged >= 25),
    avg_steps = mean(people$avg_steps),
    ci_low = interval[["low"]],
    ci_high = interval[["high"]],
    step_goal_rate = mean(people$step_goal_rate)
  )
})

weekday_user <- daily |>
  group_by(id, day_of_week) |>
  summarise(avg_steps = mean(total_steps), .groups = "drop")

weekday_participant <- weekday_user |>
  group_by(day_of_week) |>
  summarise(
    participant_values = list(avg_steps),
    participants = n(),
    .groups = "drop"
  ) |>
  mutate(
    avg_steps = map_dbl(participant_values, mean),
    ci = map2(
      participant_values,
      as.integer(day_of_week),
      ~
      bootstrap_mean(
        .x,
        iterations = bootstrap_iterations,
        seed = bootstrap_seed + .y
      )
    ),
    ci_low = map_dbl(ci, "low"),
    ci_high = map_dbl(ci, "high")
  ) |>
  select(-participant_values, -ci)

# Compare days inside the same person. Whether two separate intervals overlap does not
# answer this question, because the same people appear in both.
top_day <- as.character(weekday_participant$day_of_week[which.max(weekday_participant$avg_steps)])

weekday_differences <- weekday_user |>
  mutate(day_of_week = as.character(day_of_week)) |>
  inner_join(
    weekday_user |>
      filter(day_of_week == top_day) |>
      select(id, top_day_steps = avg_steps),
    by = "id"
  ) |>
  filter(day_of_week != top_day) |>
  mutate(difference = top_day_steps - avg_steps) |>
  group_by(compared_with = day_of_week) |>
  summarise(
    highest_day = top_day,
    avg_difference_steps = mean(difference),
    interval = list(
      bootstrap_mean(difference, iterations = paired_iterations, seed = bootstrap_seed)
    ),
    participants = n(),
    participants_higher = sum(difference > 0),
    .groups = "drop"
  ) |>
  mutate(
    ci_low = map_dbl(interval, "low"),
    ci_high = map_dbl(interval, "high")
  ) |>
  select(
    highest_day, compared_with, avg_difference_steps, ci_low, ci_high,
    participants, participants_higher
  ) |>
  arrange(desc(avg_difference_steps))

hourly_user <- hourly |>
  group_by(id, hour_of_day) |>
  summarise(avg_steps = mean(step_total), .groups = "drop")

hourly_participant <- hourly_user |>
  group_by(hour_of_day) |>
  summarise(
    participant_values = list(avg_steps),
    participants = n(),
    .groups = "drop"
  ) |>
  mutate(
    avg_steps = map_dbl(participant_values, mean),
    ci = map2(
      participant_values,
      hour_of_day,
      ~
      bootstrap_mean(
        .x,
        iterations = bootstrap_iterations,
        seed = bootstrap_seed + .y + 20
      )
    ),
    ci_low = map_dbl(ci, "low"),
    ci_high = map_dbl(ci, "high")
  ) |>
  select(-participant_values, -ci)

# Sleep association, for the night after the steps and for the night before them. The
# earlier versions used only the night before, because they matched equal calendar dates.
minimum_nights <- 5

sleep_models <- function(sleep_column, sleep_night) {
  matched <- daily |>
    mutate(night_sleep_hours = .data[[sleep_column]]) |>
    filter(!is.na(night_sleep_hours)) |>
    add_count(id, name = "nights") |>
    filter(nights >= minimum_nights) |>
    mutate(steps_1000 = total_steps / 1000)

  naive_model <- lm(night_sleep_hours ~ steps_1000, data = matched)
  naive_interval <- confint(naive_model, "steps_1000")

  within <- within_participant_slope(
    matched$id,
    matched$steps_1000,
    matched$night_sleep_hours,
    iterations = bootstrap_iterations,
    seed = bootstrap_seed
  )

  user_means <- matched |>
    group_by(id) |>
    summarise(across(c(night_sleep_hours, steps_1000), mean), .groups = "drop")
  between_model <- lm(night_sleep_hours ~ steps_1000, data = user_means)
  between_interval <- confint(between_model, "steps_1000")

  association <- tibble(
    sleep_night = sleep_night,
    estimand = c(
      "Naive day level association",
      "Within participant association",
      "Between participant association"
    ),
    estimate_hours_per_1000_steps = c(
      safe_coefficient(naive_model, "steps_1000"),
      within$estimate,
      safe_coefficient(between_model, "steps_1000")
    ),
    ci_low = c(naive_interval[1], within$ci_low, between_interval[1]),
    ci_high = c(naive_interval[2], within$ci_high, between_interval[2]),
    participants = nrow(user_means),
    observations = c(nrow(matched), nrow(matched), nrow(user_means)),
    method = c(
      "Ordinary least squares; repeated days treated as independent",
      "Participant fixed effects with participant cluster bootstrap",
      "Regression of participant level means"
    )
  )
  leave_one_out <- within$leave_one_out |>
    as_tibble() |>
    transmute(
      sleep_night = sleep_night,
      participant_left_out = id,
      nights = observations,
      weight_share,
      estimate_without
    ) |>
    arrange(desc(weight_share))

  list(association = association, leave_one_out = leave_one_out)
}

sleep_results <- list(
  sleep_models("next_night_sleep_hours", "Night after the steps"),
  sleep_models("sleep_hours", "Night before the steps")
)
sleep_association <- map_dfr(sleep_results, "association")
sleep_leave_one_out <- map_dfr(sleep_results, "leave_one_out")

estimand_sensitivity <- tibble(
  metric = c(
    "Average daily steps",
    "Sedentary hours on days with a sleep record",
    "10k step day share"
  ),
  observation_weighted = c(
    mean(daily$total_steps),
    mean(daily$sedentary_hours_sleep_days, na.rm = TRUE),
    mean(daily$step_goal_achieved)
  ),
  participant_weighted = c(
    mean(participant_daily$avg_steps),
    mean(participant_daily$avg_sedentary_hours_sleep_days, na.rm = TRUE),
    mean(participant_daily$step_goal_rate)
  )
) |>
  mutate(difference = participant_weighted - observation_weighted)

participant_coverage <- daily |>
  group_by(id) |>
  summarise(
    activity_days = n(),
    sleep_days = sum(sleep_logged),
    weight_days = sum(weight_logged),
    sleep_coverage = mean(sleep_logged),
    weight_coverage = mean(weight_logged),
    .groups = "drop"
  )

# Sleep tracking is a habit of some people, not a random gap: most participants record
# either most of their nights or none.
sleep_coverage_groups <- participant_coverage |>
  mutate(
    sleep_coverage_group = case_when(
      sleep_days == 0 ~ "No days with a sleep record",
      sleep_coverage < 0.5 ~ "Fewer than half of their days",
      TRUE ~ "At least half of their days"
    )
  ) |>
  group_by(sleep_coverage_group) |>
  summarise(
    participants = n(),
    avg_sleep_coverage = mean(sleep_coverage),
    .groups = "drop"
  ) |>
  arrange(desc(avg_sleep_coverage))

missingness <- tibble(
  metric = c(
    "Daily activity observations",
    "Participants with activity",
    "Daily observations with sleep",
    "Participants with sleep",
    "Daily observations with weight",
    "Participants with weight"
  ),
  value = c(
    nrow(daily),
    n_distinct(daily$id),
    sum(daily$sleep_logged),
    sum(participant_coverage$sleep_days > 0),
    sum(daily$weight_logged),
    sum(participant_coverage$weight_days > 0)
  )
)

# The one list of recommendations. The report, the brief, and the dashboard all use it.
# All three are features of the Bellabeat app.
product_experiments <- tribble(
  ~title, ~hypothesis, ~intervention, ~primary_metric, ~guardrail, ~design,
  "Routine timed movement prompt",
  "A prompt timed to a person's own routine increases meaningful movement",
  "Personalized prompt in the Bellabeat app near each user's historically active midday or evening window",
  "Incremental active minutes per user day",
  "Prompt opt out rate",
  "Randomized user level trial with a neutral notification control",
  "Weekly movement and recovery summary",
  "A combined movement and recovery summary improves weekly engagement",
  "Weekly summary in the Bellabeat app that pairs movement consistency with sleep logging",
  "Four week retained weekly active users",
  "Notification dismissals and sleep tracking opt outs",
  "Randomized user level trial stratified by baseline engagement",
  "Opt in sleep tracking setup",
  "A clear opt in setup increases sleep coverage without reducing trust",
  "Sleep tracking setup in the Bellabeat app that explains privacy and asks for consent",
  "Share of eligible nights with a sleep record",
  "Consent abandonment and feature disablement",
  "Staged experiment with privacy review and explicit consent"
)

round_numeric <- function(data, digits = 6) {
  data |>
    mutate(across(where(is.numeric), ~ round(.x, digits)))
}

write_csv(round_numeric(participant_metrics), here("data", "processed", "summary_participant_metrics.csv"))
write_csv(round_numeric(day_rule_comparison), here("data", "processed", "summary_day_rule_comparison.csv"))
write_csv(round_numeric(weekday_participant), here("data", "processed", "summary_weekday_participant.csv"))
write_csv(round_numeric(weekday_differences), here("data", "processed", "summary_weekday_differences.csv"))
write_csv(round_numeric(hourly_participant), here("data", "processed", "summary_hourly_participant.csv"))
write_csv(round_numeric(sleep_association), here("data", "processed", "summary_sleep_association.csv"))
write_csv(round_numeric(sleep_leave_one_out), here("data", "processed", "summary_sleep_leave_one_out.csv"))
write_csv(round_numeric(estimand_sensitivity), here("data", "processed", "summary_estimand_sensitivity.csv"))
write_csv(round_numeric(participant_coverage), here("data", "processed", "participant_coverage.csv"))
write_csv(round_numeric(sleep_coverage_groups), here("data", "processed", "summary_sleep_coverage_groups.csv"))
write_csv(missingness, here("data", "processed", "summary_missingness.csv"))
write_csv(product_experiments, here("data", "processed", "product_experiments.csv"))

message("Participant aware inference and clustered uncertainty complete.")
