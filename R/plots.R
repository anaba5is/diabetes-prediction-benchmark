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
