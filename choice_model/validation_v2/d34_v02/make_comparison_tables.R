# Assembles the curated D34 wave 1 comparison tables (v0.1.10 registered result beside v0.2) from the two sets of run files.
# v0.1.10 values are read from results/aca_ptc_reconciliation/{cms_test,state_contrast,expiration_contrast}; v0.2 from
# choice_model/output/d34_v02/. No value is recomputed here and no verdict rule is applied here.
# OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/d34_v02/make_comparison_tables.R
suppressPackageStartupMessages(library(data.table))
setDTthreads(1L)
old <- "results/aca_ptc_reconciliation"; new <- "choice_model/output/d34_v02"; out <- "results/validation_v2/d34_v02"
dir.create(out, recursive = TRUE, showWarnings = FALSE)
note <- paste("v0.1.10 used the permanent employer-offer response; v0.2 holds offers fixed (D80), so offer-driven Marketplace moves are absent from v0.2.",
              "Universe: modeled people only. No level alignment.")

# Stock test
o <- fread(file.path(old, "cms_test/endpoints.csv")); n <- fread(file.path(new, "stock/endpoints.csv"))
stock <- merge(o[, .(year, role, endpoint, cms_point, cms_lo, cms_hi, v0110_model = model, v0110_disc_lo = disc_lo, v0110_disc_hi = disc_hi, v0110_verdict = verdict)],
               n[, .(year, endpoint, v02_model = model, v02_disc_lo = disc_lo, v02_disc_hi = disc_hi, v02_verdict = verdict, v02_note = note)],
               by = c("year", "endpoint"), sort = FALSE)
stock[, table_note := note]
fwrite(stock, file.path(out, "stock_endpoints.csv"))
fwrite(merge(fread(file.path(old, "cms_test/stock_verdict.csv"))[, .(year, role, v0110_stock_verdict = stock_verdict)],
             fread(file.path(new, "stock/stock_verdict.csv"))[, .(year, v02_stock_verdict = stock_verdict)], by = "year"),
       file.path(out, "stock_verdict.csv"))

# State contrast
s1o <- fread(file.path(old, "state_contrast/s1.csv")); s1n <- fread(file.path(new, "state/s1.csv"))
s2o <- fread(file.path(old, "state_contrast/s2.csv")); s2n <- fread(file.path(new, "state/s2.csv"))
pick1 <- function(x, v) x[, .(version = v, endpoint = "S1", analysis, n_states, observed_decline, model_decline, R_point, R_lo, R_hi, verdict)]
pick2 <- function(x, v) x[, .(version = v, endpoint = "S2", analysis, n_states, iv_slope, iv_lo90, iv_hi90, first_stage_F, split_half_r, iv_reverse_slope, ols_slope, verdict)]
fwrite(rbind(pick1(s1o, "v0.1.10"), pick1(s1n, "v0.2")), file.path(out, "state_s1.csv"))
fwrite(rbind(pick2(s2o, "v0.1.10"), pick2(s2n, "v0.2")), file.path(out, "state_s2.csv"))
fwrite(fread(file.path(new, "state/cps_sample_by_state.csv"))[order(exp_cps_persons_scen)], file.path(out, "state_cps_sample_v02.csv"))
fwrite(fread(file.path(new, "state/exclusions.csv")), file.path(out, "state_exclusions_v02.csv"))

# Expiration contrast
eo <- fread(file.path(old, "expiration_contrast/endpoints.csv")); en <- fread(file.path(new, "expiration/endpoints.csv"))
es <- fread(file.path(new, "expiration_sens_2025base/endpoints.csv"))
cols <- c("endpoint", "pairing", "governs", "model_decline", "obs_decline_lo", "obs_decline_hi", "R_lo", "R_hi", "R_point", "verdict_k3", "verdict_k2_sensitivity", "dropped_states", "dropped_share")
fwrite(rbind(cbind(version = "v0.1.10", eo[, ..cols]), cbind(version = "v0.2", en[, ..cols])), file.path(out, "expiration_endpoints.csv"))
fwrite(cbind(version = "v0.2, 2025 base (Backcast 1 person file), sensitivity, no verdict", es[, ..cols]), file.path(out, "expiration_sensitivity_2025base.csv"))

# Run facts
fwrite(fread(file.path(new, "reconciliation.csv")), file.path(out, "reconciliation_person_table_vs_market.csv"))
fwrite(fread(file.path(new, "run_meta.csv")), file.path(out, "run_meta.csv"))
message("Wrote curated tables to ", out)
