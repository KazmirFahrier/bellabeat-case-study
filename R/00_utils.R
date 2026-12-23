# Shared validation, participant bootstrap, and fixed effects helpers.

assert_columns <- function(data, required, dataset_name) {
  missing <- setdiff(required, names(data))
  if (length(missing) > 0) {
    stop(
      dataset_name,
      " is missing required columns: ",
      paste(missing, collapse = ", "),
      call. = FALSE
    )
  }
  invisible(data)
}

assert_unique_key <- function(data, key, dataset_name) {
  duplicated_rows <- duplicated(data[key])
  if (any(duplicated_rows)) {
    stop(dataset_name, " contains duplicate key rows after cleaning.", call. = FALSE)
  }
  invisible(data)
}

bootstrap_mean <- function(values, iterations = 2000, seed = 20260819) {
  values <- values[is.finite(values)]
  if (length(values) < 2) {
    return(c(low = NA_real_, high = NA_real_))
  }
  set.seed(seed)
  draws <- replicate(
    iterations,
    mean(sample(values, length(values), replace = TRUE))
  )
  stats::quantile(draws, c(0.025, 0.975), names = FALSE, na.rm = TRUE) |>
    stats::setNames(c("low", "high"))
}

safe_coefficient <- function(model, term) {
  coefficients <- stats::coef(model)
  if (!term %in% names(coefficients)) {
    return(NA_real_)
  }
  unname(coefficients[[term]])
}

# Slope of outcome on predictor after removing each participant's own average, with a
# participant cluster bootstrap. The slope is a ratio of two sums over participants, so a
# resample only needs each participant's two sums and no model has to be refitted. The
# estimate equals the coefficient from lm(outcome ~ predictor + factor(id)).
within_participant_slope <- function(id, predictor, outcome, iterations = 2000, seed = 20260819) {
  users <- unique(id)
  group <- match(id, users)
  centre <- function(values) values - stats::ave(values, group)
  x <- centre(predictor)
  y <- centre(outcome)
  sum_xx <- as.vector(rowsum(x * x, group))
  sum_xy <- as.vector(rowsum(x * y, group))

  set.seed(seed)
  draws <- replicate(iterations, {
    sampled <- sample(seq_along(users), length(users), replace = TRUE)
    sum(sum_xy[sampled]) / sum(sum_xx[sampled])
  })
  interval <- stats::quantile(draws[is.finite(draws)], c(0.025, 0.975), names = FALSE)

  list(
    estimate = sum(sum_xy) / sum(sum_xx),
    ci_low = interval[1],
    ci_high = interval[2],
    leave_one_out = data.frame(
      id = users,
      observations = as.vector(table(group)),
      weight_share = sum_xx / sum(sum_xx),
      estimate_without = (sum(sum_xy) - sum_xy) / (sum(sum_xx) - sum_xx)
    )
  )
}
