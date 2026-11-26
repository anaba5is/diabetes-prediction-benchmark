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

paired_intervals <- function(outcome, network, logistic, repetitions = 2000L) {
  statistics <- function(rows) {
    labels <- outcome[rows]
    c(
      average_precision = average_precision(labels, network[rows]) -
        average_precision(labels, logistic[rows]),
      log_loss = log_loss(labels, network[rows]) - log_loss(labels, logistic[rows])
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
    network_minus_logistic = unname(estimates),
    lower_95 = unname(percentiles[1L, ]),
    upper_95 = unname(percentiles[2L, ])
  )
}
