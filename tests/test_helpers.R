# Unit tests for the helpers in R/00_utils.R. They need no data and no packages.

source(file.path("R", "00_utils.R"))

fails <- function(expression) {
  inherits(try(expression, silent = TRUE), "try-error")
}

# Input checks stop on a missing column and on a repeated key, and pass otherwise.
sample_days <- data.frame(id = c("P01", "P01", "P02"), day = c(1, 2, 1))
stopifnot(!fails(assert_columns(sample_days, c("id", "day"), "sample")))
stopifnot(fails(assert_columns(sample_days, c("id", "steps"), "sample")))
stopifnot(!fails(assert_unique_key(sample_days, c("id", "day"), "sample")))
stopifnot(fails(assert_unique_key(sample_days, "id", "sample")))

# Identical values have no uncertainty, one value has no interval, and missing values are
# dropped before resampling.
stopifnot(bootstrap_mean(rep(5, 10)) == c(5, 5))
stopifnot(is.na(bootstrap_mean(5)))
stopifnot(identical(bootstrap_mean(c(1, 2, 9, NA, NaN)), bootstrap_mean(c(1, 2, 9))))

# The interval is reproducible, contains the mean, and comes close to the textbook interval
# for a large sample.
set.seed(1)
values <- rnorm(400, mean = 100, sd = 20)
interval <- bootstrap_mean(values)
textbook <- mean(values) + c(-1.96, 1.96) * sd(values) / sqrt(length(values))
stopifnot(identical(interval, bootstrap_mean(values)))
stopifnot(interval[["low"]] < mean(values), mean(values) < interval[["high"]])
stopifnot(abs(interval - textbook) < 0.3)

# A coefficient that is not in the model is missing, not an error.
line <- lm(dist ~ speed, data = datasets::cars)
stopifnot(abs(safe_coefficient(line, "speed") - 3.932409) < 1e-6)
stopifnot(is.na(safe_coefficient(line, "weight")))

# The within participant slope equals the fixed effects regression, also after leaving one
# participant out, and ignores differences between participants.
set.seed(2)
people <- data.frame(id = rep(sprintf("P%02d", 1:8), times = 5:12))
people$x <- rnorm(nrow(people))
people$y <- 0.5 * people$x + 10 * as.integer(factor(people$id)) + rnorm(nrow(people))
fit <- within_participant_slope(people$id, people$x, people$y, iterations = 500)
full_model <- lm(y ~ x + factor(id), data = people)
stopifnot(abs(fit$estimate - coef(full_model)[["x"]]) < 1e-10)
stopifnot(fit$ci_low < fit$estimate, fit$estimate < fit$ci_high)

reduced_model <- lm(y ~ x + factor(id), data = people[people$id != "P03", ])
without_p03 <- fit$leave_one_out$estimate_without[fit$leave_one_out$id == "P03"]
stopifnot(abs(without_p03 - coef(reduced_model)[["x"]]) < 1e-10)
stopifnot(abs(sum(fit$leave_one_out$weight_share) - 1) < 1e-10)
stopifnot(fit$leave_one_out$observations == 5:12)

message("R helper tests passed.")
