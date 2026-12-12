log_loss <- function(outcome, scores) {
  scores <- pmin(pmax(scores, 1e-15), 1 - 1e-15)
  -mean(outcome * log(scores) + (1 - outcome) * log1p(-scores))
}

roc_auc <- function(outcome, scores) {
  positives <- sum(outcome)
  negatives <- length(outcome) - positives
  if (positives == 0 || negatives == 0) {
    return(NA_real_)
  }
  positive_rank_sum <- sum(rank(scores, ties.method = "average")[outcome == 1L])
  (positive_rank_sum - positives * (positives + 1) / 2) / (positives * negatives)
}

precision_recall <- function(outcome, scores) {
  ranked <- order(scores, decreasing = TRUE)
  cutoffs <- cumsum(rle(scores[ranked])$lengths)
  true_positives <- cumsum(outcome[ranked])[cutoffs]
  data.frame(
    recall = c(0, true_positives / sum(outcome)),
    precision = c(1, true_positives / cutoffs)
  )
}

average_precision <- function(outcome, scores) {
  curve <- precision_recall(outcome, scores)
  sum(diff(curve$recall) * curve$precision[-1L])
}

test_metrics <- function(outcome, scores, threshold = 0.5) {
  positive <- outcome == 1L
  predicted_positive <- scores >= threshold
  data.frame(
    average_precision = average_precision(outcome, scores),
    roc_auc = roc_auc(outcome, scores),
    log_loss = log_loss(outcome, scores),
    brier = mean((outcome - scores)^2),
    accuracy = mean(positive == predicted_positive),
    sensitivity = mean(predicted_positive[positive]),
    specificity = mean(!predicted_positive[!positive]),
    tp = sum(positive & predicted_positive),
    fp = sum(!positive & predicted_positive),
    tn = sum(!positive & !predicted_positive),
    fn = sum(positive & !predicted_positive)
  )
}

calibration_points <- function(outcome, scores) {
  breaks <- seq(0, 1, length.out = 7L)
  bins <- cut(scores, breaks, include.lowest = TRUE, right = FALSE, labels = FALSE)
  occupied <- split(seq_along(scores), bins)
  do.call(rbind, lapply(occupied, function(rows) {
    data.frame(
      bin_lower = breaks[bins[rows[1L]]],
      bin_upper = breaks[bins[rows[1L]] + 1L],
      n = length(rows),
      mean_score = mean(scores[rows]),
      observed_fraction = mean(outcome[rows])
    )
  }))
}

# Both score vectors must follow the same held-out row order. A single draw
# indexes the labels and both predictions, preserving their dependence.
paired_differences <- function(outcome, candidate, reference, repetitions = 2000L) {
  valid_scores <- function(scores) {
    is.numeric(scores) && is.null(dim(scores)) && length(scores) == length(outcome) &&
      all(is.finite(scores)) && all(scores >= 0 & scores <= 1)
  }
  if (!is.numeric(outcome) || !is.null(dim(outcome)) || !setequal(outcome, c(0L, 1L))) {
    stop("Paired intervals require binary outcomes with both classes present.")
  }
  if (!valid_scores(candidate) || !valid_scores(reference)) {
    stop("Expected one finite probability per held-out row for each comparison.")
  }
  if (!is.numeric(repetitions) || length(repetitions) != 1L || !is.finite(repetitions) ||
      repetitions < 2 || repetitions != floor(repetitions)) {
    stop("Expected an integer number of at least two bootstrap repetitions.")
  }

  statistics <- function(rows) {
    labels <- outcome[rows]
    c(
      average_precision = average_precision(labels, candidate[rows]) -
        average_precision(labels, reference[rows]),
      log_loss = log_loss(labels, candidate[rows]) - log_loss(labels, reference[rows])
    )
  }

  by_class <- split(seq_along(outcome), outcome)
  draws <- replicate(repetitions, {
    rows <- unlist(lapply(by_class, function(class_rows) {
      class_rows[sample.int(length(class_rows), replace = TRUE)]
    }), use.names = FALSE)
    statistics(rows)
  })
  percentiles <- apply(draws, 1L, stats::quantile, probs = c(0.025, 0.975))
  estimates <- statistics(seq_along(outcome))
  data.frame(
    metric = names(estimates),
    difference = unname(estimates),
    lower_95 = unname(percentiles[1L, ]),
    upper_95 = unname(percentiles[2L, ])
  )
}

paired_intervals <- function(outcome, network, logistic, repetitions = 2000L) {
  result <- paired_differences(outcome, network, logistic, repetitions)
  names(result)[names(result) == "difference"] <- "network_minus_logistic"
  result
}

feature_intervals <- function(outcome, comparisons, repetitions = 2000L) {
  full <- comparisons$all_predictors$scores
  reduced <- comparisons$without_tolerance_test$scores
  do.call(rbind, lapply(c("logistic", "neural_network"), function(model) {
    result <- paired_differences(outcome, full[[model]], reduced[[model]], repetitions)
    names(result)[names(result) == "difference"] <- "all_minus_without_tolerance_test"
    cbind(model = model, result)
  }))
}
