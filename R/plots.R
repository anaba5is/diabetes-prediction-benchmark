plot_evaluation <- function(file, outcome, model_scores, calibration) {
  grDevices::png(file, width = 1600, height = 730, res = 144, type = "cairo")
  on.exit(grDevices::dev.off(), add = TRUE)
  graphics::par(
    mfrow = c(1, 2), mar = c(4.2, 4.1, 2.8, 0.8), oma = c(0, 0, 2, 0),
    mgp = c(2.55, 0.75, 0), las = 1, bty = "l", col.axis = "#334155"
  )

  colors <- c(logistic = "#244A70", neural_network = "#B04416")
  model_labels <- c("Logistic regression", "Neural network")
  graphics::plot(
    NA, xlim = c(0, 1), ylim = c(0, 1), xaxs = "i", yaxs = "i",
    main = "Precision-recall", xlab = "Recall", ylab = "Precision"
  )
  graphics::grid(col = "#E2E8F0", lty = 1)
  graphics::abline(h = mean(outcome), col = "#64748B", lty = 3, lwd = 1.6)
  for (i in seq_along(colors)) {
    curve <- precision_recall(outcome, model_scores[[names(colors)[i]]])
    graphics::lines(curve, type = "S", col = colors[i], lty = i, lwd = 2)
  }
  graphics::legend(
    "bottomleft", c(model_labels, "Test-set prevalence"),
    col = c(colors, "#64748B"), lty = c(1, 2, 3), lwd = 2,
    cex = 0.83, bty = "n", inset = 0.035
  )

  graphics::plot(
    NA, xlim = c(0, 1), ylim = c(0, 1), xaxs = "i", yaxs = "i",
    main = "Calibration by score bin",
    xlab = "Mean predicted probability", ylab = "Observed positive fraction"
  )
  graphics::grid(col = "#E2E8F0", lty = 1)
  graphics::abline(a = 0, b = 1, col = "#64748B", lty = 3, lwd = 1.6)
  for (i in seq_along(colors)) {
    points <- calibration[calibration$model == names(colors)[i], ]
    graphics::points(
      points$mean_score, points$observed_fraction, col = colors[i],
      pch = c(16, 17)[i], cex = 0.75 + sqrt(points$n) / 7
    )
  }
  graphics::legend(
    "topleft", model_labels, col = colors, pch = c(16, 17),
    cex = 0.83, bty = "n", inset = 0.035
  )

  graphics::mtext(
    sprintf("Tolerance-test inputs excluded | %d held-out synthetic rows", length(outcome)),
    outer = TRUE, line = 0.65, font = 2, cex = 1.15, col = "#0F172A"
  )
}

plot_feature_differences <- function(file, effects) {
  grDevices::png(file, width = 1600, height = 590, res = 144, type = "cairo")
  on.exit(grDevices::dev.off(), add = TRUE)
  graphics::par(
    mfrow = c(1, 2), mar = c(3.2, 1.4, 3.3, 1.4), oma = c(1.8, 0, 2.7, 0),
    mgp = c(2, 0.6, 0), las = 1, bty = "n", col.axis = "#475569"
  )
  colors <- c(logistic = "#244A70", neural_network = "#B04416")
  labels <- c(logistic = "Logistic regression", neural_network = "Neural network")
  titles <- c(average_precision = "Average precision", log_loss = "Log loss")
  directions <- c(average_precision = "Higher is better", log_loss = "Lower is better")
  for (metric in names(titles)) {
    data <- effects[effects$metric == metric, ]
    limits <- range(0, data$lower_95, data$upper_95)
    ticks <- pretty(limits, n = 5)
    graphics::plot(
      NA, xlim = range(ticks), ylim = c(0, 2.2), xaxs = "i", yaxs = "i",
      xlab = "", ylab = "", axes = FALSE
    )
    graphics::axis(1, at = ticks, lwd = 0, lwd.ticks = 1, col.ticks = "#CBD5E1", cex.axis = 0.9)
    for (center in c(1.4, 0.32)) {
      graphics::segments(ticks, center - 0.27, ticks, center + 0.27, col = "#E2E8F0")
      graphics::segments(0, center - 0.27, 0, center + 0.27, col = "#64748B", lty = 2, lwd = 1.5)
    }
    graphics::mtext(titles[metric], line = 1.55, adj = 0, font = 2, col = "#0F172A")
    graphics::mtext(directions[metric], line = 0.3, adj = 0, cex = 0.85, col = "#475569")
    y <- c(1.4, 0.32)
    color <- colors[data$model]
    estimate <- data$all_minus_without_tolerance_test
    graphics::segments(data$lower_95, y, data$upper_95, y, lwd = 3, col = color)
    graphics::points(estimate, y, pch = c(16, 17), cex = 1.5, col = color)
    graphics::text(min(ticks), y + 0.43, labels[data$model], adj = 0, col = color, font = 2, cex = 0.86)
    graphics::text(max(ticks), y + 0.43, sprintf("%+.3f", estimate), adj = 1, col = color, cex = 0.86)
  }
  graphics::mtext("Change after adding glucose and insulin", outer = TRUE,
                  line = 0.75, font = 2, cex = 1.25, col = "#0F172A")
  graphics::mtext("All inputs minus reduced inputs   |   95% paired bootstrap intervals",
                  side = 1, outer = TRUE, line = 0.3, cex = 0.9, col = "#475569")
}
