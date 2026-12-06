# =============================================================================
# test_p4_preset.R   (Step 2, Part B)
# Tests:
#   1. OASDI wage-base cap on T2a employer FICA (cm_esi_pt_wage): below cap, above cap, straddling cap, and OFF identity.
#   2. cm_params("p4") projection wiring (2028L on v4): proj_inputs(), fast 1-homogeneous proj_build() vs full rebuild
#      (< 1e-10 rel diff), and eo_scenario() under enhanced PTCs with T2a/T2c/T2d active.
# Run from the repository root:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_p4_preset.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("PASS:", msg, "\n") }
t0 <- proc.time()[["elapsed"]]

# ---- 1. OASDI wage-base cap on T2a ----
p_off <- cm_params("s14", esi_passthrough = TRUE, esi_passthrough_oasdi_cap = FALSE)
p_on  <- cm_params("p4")
stopifnot(isTRUE(p_on$esi_passthrough_oasdi_cap))

w_off <- cm_esi_pt_wage(c(10000, 10000, 20000), p_off, wages = c(50000, 250000, 180000))
ok(max(abs(w_off - c(10000, 10000, 20000) / 1.0765)) < 1e-9, "oasdi cap OFF gives er / 1.0765 everywhere")

w_on <- cm_esi_pt_wage(c(10000, 10000, 20000), p_on, wages = c(50000, 250000, 180000))
exp1 <- 10000 / 1.0765
exp2 <- 10000 / 1.0145
room <- LEDGER_OASDI_CAP_2026 - 180000
exp3 <- room + (20000 - room * 1.0765) / 1.0145
ok(abs(w_on[1] - exp1) < 1e-9 && abs(w_on[2] - exp2) < 1e-9 && abs(w_on[3] - exp3) < 1e-9,
   "oasdi cap ON: exact below-cap (1.0765), above-cap (1.0145), and straddling-cap pass-through")
ok(abs(room * 1.0765 + (exp3 - room) * 1.0145 - 20000) < 1e-9, "employer total compensation identity holds at straddle")

# ---- 2. p4 projection wiring (2028L on v4) ----
bf <- cm_base_file(root)
p <- readRDS(bf)
sch <- applicable_pct_schedules()
bc <- calibrate_baseline(p, p_on, sch$current_law_2026)

ix <- proj_indices(root)
pop <- proj_pop_ratios(root)
inp <- proj_inputs(p, p_on, sch, ix[year == 2028L], pop)
ok(abs(inp$prm$esi_prem_growth_2026 / p_on$esi_prem_growth_2026 - inp$ix$r) < 1e-12,
   "proj_inputs scales esi_prem_growth_2026 by r_t when esi_passthrough = TRUE")

b_fast <- proj_build(inp, bc$S, bc$F, fast = TRUE)
ok(all(b_fast$fast) && identical(b_fast$fast_note, ""), "proj_build(fast = TRUE) runs with p4 preset and empty fast_note")

b_full <- proj_build(inp, bc$S, bc$F, fast = FALSE)
mabs <- function(a, b) max(abs(a - b))
vrel <- function(a, b) max(abs(a$v - b$v) / pmax(b$e^2 + b$v, 1))
dev_s <- max(mabs(b_fast$S$mom$un$e, b_full$S$mom$un$e), vrel(b_fast$S$mom$un, b_full$S$mom$un),
             mabs(b_fast$S$mom$plan$S$e, b_full$S$mom$plan$S$e), vrel(b_fast$S$mom$plan$S, b_full$S$mom$plan$S))
dev_f <- max(vapply(names(b_full$F$mom), function(a)
  max(mabs(b_fast$F$mom[[a]]$e, b_full$F$mom[[a]]$e), vrel(b_fast$F$mom[[a]], b_full$F$mom[[a]])), numeric(1)))
ok(dev_s < 1e-10 && dev_f < 1e-10, sprintf("p4 2028 fast moments match full rebuild (dev_s %.2e, dev_f %.2e)", dev_s, dev_f))

# Run eo_scenario in 2028L under enhanced PTCs with T2a+T2c+T2d active
S28 <- b_fast$S; F28 <- b_fast$F
V0_28 <- eo_setup(S28, F28, inp$prm)
holders28 <- eo_holders(inp$p, S28, F28, inp$prm)
gain28 <- eo_gain_universe(S28, F28, inp$p, inp$prm, b_fast$plans)
be28 <- eval_both(S28, F28, inp$prm, inp$sched$current_law, 1)
b0_28 <- silver_components(S28, F28, be28)
e28 <- eo_scenario(S28, F28, inp$prm, inp$sched$current_law, inp$sched$enhanced, be28$R, inp$prm$offer_kappa,
                   V0 = V0_28, h = holders28, base = be28, phi_base = 1, b0 = b0_28,
                   base_state = list(S = S28, F = F28, V0 = V0_28), gain = gain28)
ok(is.finite(e28$phi_std) && e28$phi_std > 0.5 && e28$phi_std < 1.2 && nrow(e28$passes) >= 1L,
   sprintf("p4 2028 enhanced PTC eo_scenario converged (phi_std %.4f, offers lost %.2fM)",
           e28$phi_std, e28$passes[.N, offers_lost_m]))

cat(sprintf("ALL PASS (%.0f s)\n", proc.time()[["elapsed"]] - t0))
