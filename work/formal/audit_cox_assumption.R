source("work/formal/run.R")
models <- list(
  TN_Cox = Surv(os, event) ~ T + N,
  Cox = Surv(os, event) ~ ns(age, 3) + sex + T + N
)
tests <- lapply(names(models), function(name) {
  fit <- coxph(models[[name]], data = d, x = TRUE, y = TRUE)
  tab <- cox.zph(fit)$table
  data.frame(model = name, term = rownames(tab), tab, row.names = NULL)
})
write.csv(do.call(rbind, tests), "work/formal/cox_ph_audit.csv", row.names = FALSE)

# A fixed-horizon model avoids assuming constant hazard ratios over time.
training <- weights_at(d)
dev <- transform(d, death_by_horizon = training$y, ipcw = training$w)
reference <- glm(death_by_horizon ~ ns(age, 3) + sex + T + N,
                 family = quasibinomial(), weights = ipcw, data = dev)
stopifnot(reference$converged, all(is.finite(coef(reference))))
validation <- prepare(read.csv("work/seer_model_data/temporal_2020.csv"))
invisible(loadNamespace("gbm"))
locked <- readRDS("work/formal/locked_model_restricted.rds")
stopifnot(locked$winner == "GBM", locked$horizon == horizon)
risk <- cbind(
  fixed_horizon_logistic = validate_risk(predict(reference, validation, type = "response"), nrow(validation)),
  cox = validate_risk(locked$fit$Cox(validation[, features]), nrow(validation)),
  gbm = validate_risk(locked$fit$ML(validation[, features]), nrow(validation))
)
measure <- function(records, predictions) {
  w <- weights_at(records)
  brier <- colMeans((predictions - w$y)^2 * w$w)
  c(brier, logistic_minus_cox = unname(brier[1] - brier[2]),
    gbm_minus_logistic = unname(brier[3] - brier[1]))
}
point <- measure(validation, risk)
set.seed(20261116)
boot <- replicate(2000, {
  i <- sample.int(nrow(validation), replace = TRUE)
  measure(validation[i, ], risk[i, , drop = FALSE])
})
limits <- t(apply(boot, 1, quantile, c(.025, .975)))
out <- data.frame(metric = names(point), estimate = unname(point),
                  lower = limits[, 1], upper = limits[, 2], bootstrap_n = ncol(boot))
write.csv(out, "work/formal/fixed_horizon_sensitivity.csv", row.names = FALSE)
