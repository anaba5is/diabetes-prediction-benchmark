source("R/benchmark.R")
source("R/metrics.R")

# Held-out measurements must not alter the training median, center or scale.
training <- cbind(glucose = c(1, 2, NA, 7), mass = c(3, NA, 5, 7))
held_out <- cbind(glucose = c(NA, 1000), mass = c(NA, 1000))
preprocessor <- fit_preprocessor(training)
stopifnot(identical(unname(preprocessor$medians), c(2, 5)))
target <- transform_predictors(held_out, preprocessor)
stopifnot(isTRUE(all.equal(
  unname(target[1L, ]),
  unname((preprocessor$medians - preprocessor$centers) / preprocessor$scales)
)))
stopifnot(isTRUE(all.equal(
  unname(colMeans(transform_predictors(training, preprocessor))), c(0, 0)
)))

# Stratification maintains class proportions and each training fold has both classes.
labels <- rep(c(0L, 1L), times = c(30, 20))
set.seed(42)
held_out_rows <- stratified_test_rows(labels)
stopifnot(length(held_out_rows) == 10L, sum(labels[held_out_rows]) == 4L)
folds <- stratified_folds(labels[-held_out_rows])
stopifnot(all(table(folds, labels[-held_out_rows]) > 0L))

# Hand-check ties, a perfect ranking and the constant-score baseline.
labels <- c(1L, 0L, 1L, 0L)
stopifnot(roc_auc(labels, c(0.9, 0.2, 0.8, 0.1)) == 1)
stopifnot(average_precision(labels, c(0.9, 0.2, 0.8, 0.1)) == 1)
stopifnot(roc_auc(labels, rep(0.5, 4)) == 0.5)
stopifnot(average_precision(labels, rep(0.5, 4)) == 0.5)
stopifnot(isTRUE(all.equal(average_precision(labels, c(0.8, 0.8, 0.7, 0.5)), 7 / 12)))
stopifnot(is.finite(log_loss(labels, c(1, 0, 0, 1))))
stopifnot(sum(calibration_points(labels, c(0, 0.4, 0.6, 1))$n) == 4L)

# Reusing the identical scores for both models gives zero paired differences.
set.seed(42)
comparison <- paired_intervals(labels, c(0.9, 0.2, 0.8, 0.1), c(0.9, 0.2, 0.8, 0.1), 20L)
stopifnot(all(comparison[-1L] == 0))
cat("Benchmark checks passed.\n")
