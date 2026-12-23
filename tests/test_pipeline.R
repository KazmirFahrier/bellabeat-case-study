source(file.path("tests", "test_helpers.R"))
source(file.path("R", "run_all.R"))

read_summary <- function(name) {
  utils::read.csv(file.path("data", "processed", name), check.names = FALSE)
}

required_outputs <- c(
  "summary_data_quality.csv",
  "summary_participant_metrics.csv",
  "summary_day_rule_comparison.csv",
  "summary_weekday_participant.csv",
  "summary_weekday_differences.csv",
  "summary_hourly_participant.csv",
  "summary_sleep_association.csv",
  "summary_sleep_leave_one_out.csv",
  "summary_sleep_coverage_groups.csv",
  "summary_estimand_sensitivity.csv",
  "summary_missingness.csv",
  "product_experiments.csv",
  "sql_quality_checks.csv",
  "sql_day_status.csv",
  "sql_participant_kpis.csv",
  "sql_weekday_usage.csv",
  "sql_hourly_usage.csv"
)
stopifnot(all(file.exists(file.path("data", "processed", required_outputs))))

manifest <- utils::read.csv(file.path("data", "RAW_DATA_MANIFEST.csv"))
stopifnot(nrow(manifest) == 7)
stopifnot(
  manifest$sha256[manifest$file == "Fitabase archive"] ==
    "763e2c130202ee4ee5fd389dfa8faf447414d66011fa7e97cf8e6b77d1593ac7"
)

quality <- read_summary("summary_data_quality.csv")
quality_value <- function(check) as.character(quality$value[quality$check == check])
stopifnot(quality_value("daily_full_days") == "835")
stopifnot(quality_value("daily_source_rows") == "940")
stopifnot(quality_value("daily_rows_excluded") == "105")
stopifnot(quality_value("daily_days_not_worn") == "72")
stopifnot(quality_value("daily_last_days_cut_short") == "29")
stopifnot(quality_value("daily_users") == "33")
stopifnot(quality_value("sleep_source_rows") == "413")
stopifnot(quality_value("sleep_rows_consolidated") == "3")
stopifnot(quality_value("sleep_users") == "24")
stopifnot(quality_value("weight_users") == "8")
stopifnot(quality_value("hourly_rows") == "22099")

participant <- read_summary("summary_participant_metrics.csv")
steps <- participant[participant$metric == "Average daily steps", ]
stopifnot(abs(steps$estimate - 8062.42) < 0.1)
stopifnot(steps$ci_low < steps$estimate, steps$estimate < steps$ci_high)
stopifnot(steps$participants == 33)

sedentary <- participant[participant$metric == "Sedentary hours on days with a sleep record", ]
stopifnot(sedentary$participants == 24, abs(sedentary$estimate - 13.136) < 0.001)

# The first row keeps the rule used up to version 3, so the numbers of version 3 must return.
day_rules <- read_summary("summary_day_rule_comparison.csv")
stopifnot(day_rules$days == c(936, 864, 835))
stopifnot(abs(day_rules$avg_steps[1] - 7555.81) < 0.1, day_rules$participants_25_plus_days[1] == 29)
stopifnot(abs(day_rules$avg_steps[3] - steps$estimate) < 0.001)

weekday <- read_summary("summary_weekday_participant.csv")
hourly <- read_summary("summary_hourly_participant.csv")
stopifnot(nrow(weekday) == 7, nrow(hourly) == 24)
stopifnot(all(is.finite(weekday$ci_low)), all(is.finite(hourly$ci_low)))
stopifnot(weekday$day_of_week[which.max(weekday$avg_steps)] == "Saturday")
stopifnot(hourly$hour_of_day[which.max(hourly$avg_steps)] == 18)

differences <- read_summary("summary_weekday_differences.csv")
stopifnot(nrow(differences) == 6, all(differences$highest_day == "Saturday"))
stopifnot(all(differences$ci_low < differences$avg_difference_steps))
stopifnot(all(differences$avg_difference_steps < differences$ci_high))
stopifnot(differences$compared_with[differences$ci_low > 0] == "Sunday")

sleep <- read_summary("summary_sleep_association.csv")
stopifnot(nrow(sleep) == 6)
within <- sleep[sleep$estimand == "Within participant association", ]
naive <- sleep[sleep$estimand == "Naive day level association", ]
stopifnot(within$sleep_night == c("Night after the steps", "Night before the steps"))
stopifnot(within$participants == c(17, 18), within$observations == c(376, 382))
stopifnot(all(within$ci_low < 0), all(within$ci_high > 0))
stopifnot(naive$ci_high[naive$sleep_night == "Night before the steps"] < 0)

leave_one_out <- read_summary("summary_sleep_leave_one_out.csv")
for (night in within$sleep_night) {
  shares <- leave_one_out$weight_share[leave_one_out$sleep_night == night]
  stopifnot(length(shares) == within$participants[within$sleep_night == night])
  stopifnot(abs(sum(shares) - 1) < 1e-4)
}

sleep_groups <- read_summary("summary_sleep_coverage_groups.csv")
stopifnot(sum(sleep_groups$participants) == 33)

experiments <- read_summary("product_experiments.csv")
stopifnot(nrow(experiments) == 3)
stopifnot(all(nzchar(experiments$primary_metric)), all(nzchar(experiments$guardrail)))

figures <- list.files(file.path("output", "figures"), pattern = "[.]png$", full.names = TRUE)
stopifnot(length(figures) == 8)
stopifnot(all(file.info(figures)$size > 20000))

for (python_test in c("test_quality_gate.py", "test_artifacts.py")) {
  test_status <- system2(
    python_executable,
    file.path("tests", python_test),
    stdout = "",
    stderr = ""
  )
  stopifnot(identical(test_status, 0L))
}

message("All pipeline, scientific, and reporting checks passed.")
