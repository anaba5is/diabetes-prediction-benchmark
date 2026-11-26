diabetes_predictors <- c(
  "pregnant", "glucose", "pressure", "triceps",
  "insulin", "mass", "pedigree", "age"
)

load_synthetic_diabetes <- function() {
  if (!requireNamespace("mlbench", quietly = TRUE) ||
      utils::packageVersion("mlbench") < "2.1-11") {
    stop("Install mlbench version 2.1-11 or later to use SynthDiabetes2.")
  }

  dataset <- new.env(parent = emptyenv())
  utils::data("SynthDiabetes2", package = "mlbench", envir = dataset)
  rows <- dataset$SynthDiabetes2
  if (!is.data.frame(rows) || !all(c(diabetes_predictors, "diabetes") %in% names(rows)) ||
      !setequal(unique(as.character(rows$diabetes)), c("neg", "pos"))) {
    stop("SynthDiabetes2 does not match the documented predictor and outcome schema.")
  }

  retained <- !duplicated(rows[c(diabetes_predictors, "diabetes")])
  list(
    predictors = as.matrix(rows[retained, diabetes_predictors]),
    outcome = as.integer(rows$diabetes[retained] == "pos"),
    duplicate_rows = sum(!retained)
  )
}

stratified_test_rows <- function(outcome, test_fraction = 0.2) {
  by_class <- split(seq_along(outcome), outcome)
  sort(unlist(lapply(by_class, function(rows) {
    size <- round(length(rows) * test_fraction)
    rows[sample.int(length(rows), size)]
  }), use.names = FALSE))
}

stratified_folds <- function(outcome, fold_count = 5L) {
  fold <- integer(length(outcome))
  for (rows in split(seq_along(outcome), outcome)) {
    fold[rows] <- sample(rep_len(seq_len(fold_count), length(rows)))
  }
  fold
}

fit_preprocessor <- function(predictors) {
  medians <- apply(predictors, 2L, stats::median, na.rm = TRUE)
  if (anyNA(medians)) {
    stop("A training-fold predictor has no observed values.")
  }
  imputed <- impute_predictors(predictors, medians)
  scales <- apply(imputed, 2L, stats::sd)
  scales[scales == 0] <- 1
  list(medians = medians, centers = colMeans(imputed), scales = scales)
}

impute_predictors <- function(predictors, medians) {
  missing <- which(is.na(predictors), arr.ind = TRUE)
  predictors[missing] <- medians[missing[, "col"]]
  predictors
}

transform_predictors <- function(predictors, preprocessor) {
  imputed <- impute_predictors(predictors, preprocessor$medians)
  centered <- sweep(imputed, 2L, preprocessor$centers, "-")
  sweep(centered, 2L, preprocessor$scales, "/")
}

predict_logistic <- function(train_predictors, train_outcome, test_predictors) {
  fit <- stats::glm.fit(
    x = cbind(intercept = 1, train_predictors),
    y = train_outcome,
    family = stats::binomial()
  )
  if (!fit$converged || anyNA(fit$coefficients)) {
    stop("The logistic regression baseline did not converge to usable coefficients.")
  }
  stats::plogis(drop(cbind(intercept = 1, test_predictors) %*% fit$coefficients))
}

fit_network <- function(predictors, outcome, units, decay, seed) {
  set.seed(seed)
  fits <- lapply(seq_len(3L), function(restart) {
    nnet::nnet(
      x = predictors, y = outcome, size = units, entropy = TRUE,
      decay = decay, rang = 0.1, maxit = 1000L, trace = FALSE
    )
  })
  converged <- Filter(function(fit) fit$convergence == 0L, fits)
  if (length(converged) == 0L) {
    stop(sprintf("No network restart converged for units=%d, decay=%g.", units, decay))
  }
  loss <- vapply(converged, function(fit) fit$value, numeric(1))
  converged[[which.min(loss)]]
}

predict_network <- function(fit, predictors) {
  as.vector(stats::predict(fit, newdata = predictors, type = "raw"))
}

tune_network <- function(predictors, outcome, folds) {
  grid <- expand.grid(decay = c(1, 0.1, 0.01), units = c(2L, 4L, 8L))
  out_of_fold <- matrix(NA_real_, nrow = length(outcome), ncol = nrow(grid))

  for (fold in sort(unique(folds))) {
    validation <- folds == fold
    preprocessor <- fit_preprocessor(predictors[!validation, , drop = FALSE])
    train <- transform_predictors(predictors[!validation, , drop = FALSE], preprocessor)
    holdout <- transform_predictors(predictors[validation, , drop = FALSE], preprocessor)

    for (candidate in seq_len(nrow(grid))) {
      fit <- fit_network(
        train, outcome[!validation], grid$units[candidate], grid$decay[candidate],
        seed = 5200L + fold * 100L + candidate
      )
      out_of_fold[validation, candidate] <- predict_network(fit, holdout)
    }
  }

  grid$cv_log_loss <- apply(out_of_fold, 2L, function(scores) log_loss(outcome, scores))
  grid$selected <- seq_len(nrow(grid)) == which.min(grid$cv_log_loss)
  grid[c("units", "decay", "cv_log_loss", "selected")]
}

compare_models <- function(predictors, outcome, test_rows, folds) {
  if (anyDuplicated(predictors)) {
    stop("Duplicate predictor vectors must be resolved before evaluating this feature set.")
  }
  train_predictors <- predictors[-test_rows, , drop = FALSE]
  train_outcome <- outcome[-test_rows]
  tuning <- tune_network(train_predictors, train_outcome, folds)
  selected <- tuning[tuning$selected, ]

  preprocessor <- fit_preprocessor(train_predictors)
  train <- transform_predictors(train_predictors, preprocessor)
  test <- transform_predictors(predictors[test_rows, , drop = FALSE], preprocessor)
  test_outcome <- outcome[test_rows]
  network <- fit_network(train, train_outcome, selected$units, selected$decay, seed = 3803L)
  scores <- list(
    prevalence = rep(mean(train_outcome), length(test_outcome)),
    logistic = predict_logistic(train, train_outcome, test),
    neural_network = predict_network(network, test)
  )
  metrics <- do.call(rbind, lapply(names(scores), function(model) {
    cbind(model = model, test_metrics(test_outcome, scores[[model]]))
  }))
  calibration <- do.call(rbind, lapply(names(scores), function(model) {
    cbind(model = model, calibration_points(test_outcome, scores[[model]]))
  }))
  set.seed(3804L)
  bootstrap <- paired_intervals(test_outcome, scores$neural_network, scores$logistic)

  list(
    scores = scores, metrics = metrics, tuning = tuning,
    calibration = calibration, bootstrap = bootstrap
  )
}
