# =============================================================================
# response_grid.R
# How the singles model's policy responses depend on the preference parameters
# that are still placeholders: beta (logit scale per annual dollar), mu (nest
# dissimilarity of the two nongroup nests) and rho (CARA risk aversion; the
# uninsured get rho / 2, as in the default parameters).
#
# For every grid point the shifters are recalibrated so the base year fits
# exactly, then two scenarios are simulated with shifters held fixed:
#   1. marketplace net premiums +$100 a month (a pure price test)
#   2. enhanced premium tax credits restored for 2026
#
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/response_grid.R
# Runs in parallel (6 workers). Each worker is pinned to one thread: the first
# run (2026-11-25) let every forked worker multithread and drove the load
# average to 65 on 8 cores, taking about 50 minutes instead of about 10.
# Progress, one line per finished point, goes to choice_model/output/response_grid_progress.txt.
# Writes
# choice_model/output/response_grid_<stamp>.csv and a chart.
# =============================================================================
suppressPackageStartupMessages({ library(data.table); library(ggplot2) })
root <- normalizePath(".")
data.table::setDTthreads(1L)
Sys.setenv(OMP_NUM_THREADS = "1", VECLIB_MAXIMUM_THREADS = "1")   # inherited by forked workers
progress_file <- file.path(root, "choice_model/output/response_grid_progress.txt")
cat(format(Sys.time()), "start\n", file = progress_file)
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")

prm0 <- cm_params_from_env(); sched <- applicable_pct_schedules()
p <- readRDS(file.path(root, "data/processed/base_file/asec2026_persons_v2.rds"))
sg <- build_singles(p, prm0); d <- sg$d
plans <- build_plan_designs(p, prm0)
mom <- cm_oop_moments(d, sg$P, sg$S, plans, prm0)          # OOP moments do not depend on beta, mu, rho
prem0 <- cm_premiums(d, prm0, sched$current_law_2026)
prem1 <- prem0; prem1$C[, c("mB", "mS", "mG")] <- prem1$C[, c("mB", "mS", "mG")] + 1200
prem2 <- cm_premiums(d, prm0, sched$enhanced)
A0 <- cm_availability(d, prm0, prem0); A2 <- cm_availability(d, prm0, prem2)
rm(p); invisible(gc())

grid <- CJ(beta = c(2e-4, 4e-4, 6e-4, 8e-4, 1.2e-3), mu = c(0.3, 0.5, 0.7, 1.0), rho = c(0.5e-4, 2e-4, 5e-4))
cat(sprintf("%d grid points; default is beta 6e-4, mu 0.5, rho 2e-4\n", nrow(grid)))

run_point <- function(k) {
  g <- grid[k]
  t_start <- Sys.time()
  prm <- prm0
  prm$beta <- g$beta; prm$mu[c("MKT", "OFF")] <- g$mu; prm$rho <- g$rho; prm$rho_un <- g$rho / 2
  res <- tryCatch({
    V0 <- cm_base_utility(d, prm, prem0, mom)
    cal <- cm_calibrate(d, V0, A0, prm, verbose = FALSE)
    e0 <- cm_enrollment(d, cm_predict(d, V0, A0, cal, prm))
    e1 <- cm_enrollment(d, cm_predict(d, cm_base_utility(d, prm, prem1, mom), A0, cal, prm))
    e2 <- cm_enrollment(d, cm_predict(d, cm_base_utility(d, prm, prem2, mom), A2, cal, prm))
    ch <- function(e, grp) e[group == grp, predicted] - e0[group == grp, predicted]
    data.table(iterations = cal$iterations, ok = TRUE,
               # Scenario 1 adds $100/month; percent change / 10 = percent per $10/month.
               # (The first run, 2026-11-25 14:05, divided by 12, i.e. percent per $100/year.)
               semi_per_10_month = 100 * ch(e1, "MKT") / e0[group == "MKT", predicted] / 10,
               price_un_m = ch(e1, "UN"), price_off_m = ch(e1, "OFF"),
               eptc_mkt_m = ch(e2, "MKT"), eptc_un_m = ch(e2, "UN"), eptc_off_m = ch(e2, "OFF"),
               eptc_mcd_m = ch(e2, "MCD"), eptc_esi_m = ch(e2, "ESI"))
  }, error = function(e) data.table(iterations = NA_integer_, ok = FALSE, error = conditionMessage(e)))
  secs <- as.numeric(difftime(Sys.time(), t_start, units = "secs"))
  cat(sprintf("%s point %d/%d beta %.1e mu %.1f rho %.1e: %s, %s iterations, %.0f s\n", format(Sys.time()), k, nrow(grid),
              g$beta, g$mu, g$rho, if (res$ok) "ok" else "FAILED", res$iterations, secs), file = progress_file, append = TRUE)
  cbind(g, res, seconds = secs)
}

t0 <- Sys.time()
out <- rbindlist(parallel::mclapply(seq_len(nrow(grid)), run_point, mc.cores = 6, mc.preschedule = FALSE), fill = TRUE)
cat(sprintf("Done in %.1f minutes; %d of %d points converged\n", as.numeric(difftime(Sys.time(), t0, units = "mins")), sum(out$ok), nrow(out)))
if (any(!out$ok)) print(out[ok == FALSE])
fwrite(out, file.path(root, sprintf("choice_model/output/response_grid_%s.csv", stamp)))

show <- out[ok == TRUE, .(beta, mu, rho, semi = round(semi_per_10_month, 2), eptc_mkt = round(eptc_mkt_m, 2),
                          eptc_uninsured = round(eptc_un_m, 2), eptc_off = round(eptc_off_m, 2))]
print(show, nrows = 100)

# Chart: enhanced-PTC change in the uninsured by beta, one line per mu, panels by rho.
pd <- out[ok == TRUE]
pd[, rho_lab := factor(sprintf("rho = %s", format(rho, scientific = TRUE)), levels = sprintf("rho = %s", format(sort(unique(rho)), scientific = TRUE)))]
pd[, mu_lab := factor(sprintf("mu = %.1f", mu))]
g <- ggplot(pd, aes(beta * 1e4, -eptc_un_m, colour = mu_lab)) +
  geom_line(linewidth = 0.8) + geom_point(size = 1.6) +
  geom_vline(xintercept = 6, linetype = "dashed", colour = "grey50") +
  facet_wrap(~rho_lab, nrow = 1) +
  scale_colour_brewer(palette = "Dark2", name = NULL) +
  labs(title = "Restoring enhanced premium tax credits: fewer uninsured singles, by preference parameters",
       subtitle = "Single-person HIUs under 65, 2026, static (no premium feedback). Shifters recalibrated at every point. Dashed line: current default beta.",
       x = "beta, logit scale per $10,000 of annual cost", y = "Reduction in uninsured, millions") +
  theme_minimal(base_size = 12) + theme(panel.grid.minor = element_blank(), legend.position = "bottom")
ggsave(file.path(root, sprintf("choice_model/output/response_grid_%s.png", stamp)), g, width = 11, height = 4.8, dpi = 150)
cat("Wrote", sprintf("choice_model/output/response_grid_%s.{csv,png}", stamp), "\n")
