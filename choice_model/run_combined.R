# =============================================================================
# run_combined.R
# Singles + families together, with the nongroup premium loop. Scores
# enhanced premium tax credits restored for 2026, static and with premium
# feedback, against CBO 61734 (+3.6M insured in 2030, +3.8M in 2035;
# benchmark premiums 7.6% lower on average, 2026-2035).
#
#   OMP_NUM_THREADS=1 Rscript choice_model/run_combined.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
out_dir <- file.path(root, "choice_model/output")
prm <- cm_params_from_env(); sched <- applicable_pct_schedules()
p <- readRDS(cm_base_file_from_env(root))   # v4 default; HISIM_BASE_FILE overrides
t0 <- Sys.time()
plans <- build_plan_designs(p, prm)
S <- setup_singles(p, prm, sched$current_law_2026, plans)
F <- setup_families(p, prm, sched$current_law_2026, plans)
cat(sprintf("Setup and calibration: %.1f min\n", as.numeric(difftime(Sys.time(), t0, units = "mins"))))

# ---- Base year: pool and implied loss ratio ------------------------------------------------
b <- eval_both(S, F, prm, sched$current_law_2026, 1)
R0 <- b$R
ng_people <- sum(b$s_enr[group %in% c("MKT", "OFF"), predicted]) + sum(b$f_enr[group %in% c("MKT", "OFF"), predicted])
cat(sprintf("\nBase-year nongroup pool (modeled): %.1fM people; expected claims $%.0fB; premiums $%.0fB\n",
            ng_people, b$claims / 1e9, b$prem1 / 1e9))
cat(sprintf("Implied loss ratio (claims / premiums) R0 = %.3f. Insurers' rate-review filings (URR PUF) show individual-market\n", R0))
cat("claims / premiums of 1.03 in 2024 and 1.00 in 2022 (data/raw/cms_urr_puf_2026-11-25); a value far from that says spending and premiums are inconsistent.\n")

# ---- Enhanced PTCs: static and with premium feedback ------------------------------------------
stat <- eval_both(S, F, prm, sched$enhanced, 1)
cat("\nEnhanced PTCs restored, solving the premium loop:\n")
loop <- solve_premiums(S, F, prm, sched$enhanced, R0, base = b)   # base: silver-only loading (default since session 11)

tab <- function(e, label) rbind(
  data.table(scenario = label, unit = "singles", group = e$s_enr$group, level = e$s_enr$predicted),
  data.table(scenario = label, unit = "families", group = e$f_enr$group, level = e$f_enr$predicted))
res <- rbind(tab(b, "base"), tab(stat, "eptc_static"), tab(loop, "eptc_feedback"))
res <- res[, .(level = sum(level)), by = .(scenario, group)]
w <- dcast(res, group ~ scenario, value.var = "level")
w[, `:=`(static_change = eptc_static - base, feedback_change = eptc_feedback - base)]
cat(sprintf("\nPremium factor with enhanced PTCs: %.4f, i.e. nongroup (and benchmark) premiums %+.1f%% (CBO: -7.6%%)\n",
            loop$phi, 100 * (loop$phi - 1)))
cat("All modeled people under 65, millions:\n"); print(w[, .(group, base = round(base, 2), static_change = round(static_change, 2),
                                                              feedback_change = round(feedback_change, 2))])
cat(sprintf("\nFewer uninsured: static %.2fM, with premium feedback %.2fM (CBO: 3.6M in 2030, 3.8M in 2035)\n",
            -w[group == "UN", static_change], -w[group == "UN", feedback_change]))
cat(sprintf("Pool: R at the solution %.4f vs R0 %.4f; loop iterations %d\n", loop$R, R0, loop$iterations))

fwrite(w, file.path(out_dir, sprintf("combined_premium_loop_%s.csv", stamp)))
fwrite(data.table(R0 = R0, phi_eptc = loop$phi, claims0_b = b$claims / 1e9, premiums0_b = b$prem1 / 1e9, nongroup_people_m = ng_people),
       file.path(out_dir, sprintf("combined_premium_loop_summary_%s.csv", stamp)))
cat(sprintf("\nTotal run time %.1f minutes. Outputs stamped %s\n", as.numeric(difftime(Sys.time(), t0, units = "mins")), stamp))
