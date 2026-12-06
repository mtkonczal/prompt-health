# =============================================================================
# p4_t2b_diag.R   (NewPath Phase 4, T2b diagnostic requested by the lead after Neon's finding). ANALYSIS ONLY: no model code changes.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p4_t2b_diag.R <variant>
# variants: flat | size_mean | size_bins          both channels (the T2b modes as shipped)
#           <mode>_fw   dispersion in the FIREWALL channel only (families: utility reads the flat scalars; singles stay in full mode)
#           <mode>_ut   dispersion in the UTILITY channel only (families: the 9.96% test reads the flat scalars; singles stay in full mode)
#           <mode>_fixsh  the mode's contributions with the FLAT-mode calibrated FAMILY shifters (delta, tau, shift matrix) held fixed
# The channel splits are done by overriding cm_esi_ee_fam() (utility) / fm_ptc_eligibility() (firewall) inside this script; the model files are untouched.
# Reports (printed and written to choice_model/output/p4_t2b_diag_<variant>_<date>.csv): R0; calibrated family delta/tau; budget-cap counts;
# 60437 (permanent enhanced credits, base year 2026, kappa = prm$offer_kappa) entrants by FPL and unit type, offers lost.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
args <- commandArgs(trailingOnly = TRUE); variant <- if (length(args)) args[1] else stop("give a variant")
mode <- sub("_(fw|ut|fixsh)$", "", variant); chan <- if (grepl("_fw$", variant)) "fw" else if (grepl("_ut$", variant)) "ut" else "both"
fixsh <- grepl("_fixsh$", variant)
stopifnot(mode %in% c("flat", "size_mean", "size_bins"))
say <- function(...) cat(sprintf("%s %s\n", format(Sys.time(), "%H:%M:%S"), sprintf(...)))
M <- function(v) sum(v) / 1e6
prm <- cm_params_from_config(file.path(root, "choice_model/config/s14.R"), esi_contrib_mode = mode); sch <- applicable_pct_schedules()
stamp <- format(Sys.time(), "%Y-%m-%d"); t0 <- Sys.time()
p <- readRDS(cm_base_file(root)); plans <- build_plan_designs(p, prm)

# ---- channel overrides (families) --------------------------------------------------------------------------------------------
if (chan == "fw") {       # utility flat: utility reads the flat scalars; the firewall keeps the mode's columns
  cm_esi_ee_fam <- function(hu, prm) list(s1 = prm$esi_ee_contrib_single, s2 = prm$esi_ee_contrib_single,
                                          f1 = prm$esi_ee_contrib_family, f2 = prm$esi_ee_contrib_family)
}
if (chan == "ut") {       # firewall flat: run the original test on flat copies of the per-offer columns, then restore them
  fm_ptc_eligibility_orig <- fm_ptc_eligibility
  fm_ptc_eligibility <- function(hiu, mem, prm) {
    cols <- paste0("esi_ee_", c("s1", "s2", "f1", "f2")); sv <- lapply(cols, function(cc) data.table::copy(hiu[[cc]]))   # copy: set() with a scalar overwrites the column memory in place
    flatv <- c(prm$esi_ee_contrib_single, prm$esi_ee_contrib_single, prm$esi_ee_contrib_family, prm$esi_ee_contrib_family)
    for (i in 1:4) data.table::set(hiu, j = cols[i], value = flatv[i])
    fm_ptc_eligibility_orig(hiu, mem, prm)
    for (i in 1:4) data.table::set(hiu, j = cols[i], value = sv[[i]])
    invisible(hiu)
  }
}
S <- setup_singles(p, prm, sch$current_law_2026, plans)
F <- setup_families(p, prm, sch$current_law_2026, plans)
if (fixsh) {              # hold the flat-mode calibrated family shifters; only the premium contributions change
  say("fixsh: building flat-mode families for their shifters")
  prm_f <- cm_params_from_config(file.path(root, "choice_model/config/s14.R"), esi_contrib_mode = "flat")
  Ff <- setup_families(p, prm_f, sch$current_law_2026, plans)
  stopifnot(identical(Ff$cal$cells, F$cal$cells), nrow(Ff$cal$shift) == nrow(F$cal$shift))
  F$cal <- Ff$cal; rm(Ff); invisible(gc())
}
b <- eval_both(S, F, prm, sch$current_law_2026, 1)
say("variant %s: setup done (%.1f min); R0 %.4f", variant, as.numeric(difftime(Sys.time(), t0, units = "mins")), b$R)

# ---- (a) calibrated family shifters and budget-cap counts ---------------------------------------------------------------------
hu <- F$fam$hiu; mem <- F$fam$mem
dsum <- function(cal, tg) rbindlist(lapply(names(cal$delta), function(t) { d <- cal$delta[[t]]; w <- tg[[t]][names(d)]
  data.table(type = t, n_cells = length(d), wmean = sum(d * w) / sum(w), min = min(d), max = max(d)) }))
fd <- dsum(F$cal, F$cal$targets); fd[, model := "families"]
sd <- dsum(S$cal, S$cal$targets); sd[, model := "singles"]
cat("\nCalibrated shifters (dollars of utility; delta by cell, target-weighted mean), ", variant, "\n", sep = ""); print(rbind(fd, sd)[, .(model, type, n_cells, wmean = round(wmean), min = round(min), max = round(max))])
cat("family tau:", paste(names(F$cal$tau), round(F$cal$tau), sep = "=", collapse = ", "), "\n")
blk <- F$prem0$C >= prm$budget_frac * hu$income & F$prem0$C > 0
cap <- function(a, base) { i <- which(base); c(hius = length(i), blocked = sum(blk[i, a]), persons_M = M(hu$W[i][blk[i, a]]), share_pct = 100 * sum(hu$W[i][blk[i, a]]) / sum(hu$W[i])) }
cp <- rbind(EF1 = cap("EF1", hu$offer1), EF2 = cap("EF2", hu$offer2), mB = cap("mB", hu$n_on > 0), oB = cap("oB", hu$n_off > 0))
cat("\nBudget cap (premium >= ", prm$budget_frac, " x income) at base-year premiums, before forcing the observed alternative:\n", sep = ""); print(round(cp, 2))
cat(sprintf("HIUs whose observed alternative is cap-blocked and forced available: %d (of %d)\n", F$oa$forced, nrow(hu)))

# ---- (b) 60437 entrants ----------------------------------------------------------------------------------------------------------
V0 <- eo_setup(S, F, prm); h <- eo_holders(p, S, F, prm)
e <- eo_scenario(S, F, prm, sch$current_law_2026, sch$enhanced, b$R, prm$offer_kappa, V0 = V0, h = h, base = b)
fac <- e$factors; dv <- eo_drop_vectors(e$holders, S, F); dS <- S$d
say("scenario solved: benchmark factor %.4f, offers lost %.3fM", e$phi, e$passes[.N, offers_lost_m])
mk <- c("mB", "mS", "mG"); of <- c("oB", "oS", "oG"); types <- c("UN", "MCD", "ESI", "MKT", "OFF")
tcnt <- lapply(setNames(fm_alts, fm_alts), function(al) { ty <- fm_member_type(al, fm_member_cover(mem, al))
  sapply(types, function(t) c(rowsum(mem$wgt * (ty == t), mem$h, reorder = TRUE))) })
f_mkt <- function(ev) { P <- ev$P; Reduce(`+`, lapply(fm_alts, function(al) P[, al] * tcnt[[al]][, "MKT"])) }
s_mkt <- function(ev) ev$P[, mk[1]] * 0 + rowSums(ev$P[, mk])
sb <- s_mkt(eo_s_eval(S, S$d, prm, sch$current_law_2026, 1, FALSE)) * dS$wgt
ek <- s_mkt(eo_s_eval(S, S$d, prm, sch$enhanced, fac, FALSE)) * dS$wgt; ed <- s_mkt(eo_s_eval(S, V0$d0, prm, sch$enhanced, fac, TRUE)) * dS$wgt
se <- (1 - dv$ds) * ek + dv$ds * ed
fb <- f_mkt(eo_f_eval(F, F$fam, prm, sch$current_law_2026, 1, character(0)))
fs <- list(list(f = F$fam, k = character(0), nm = "00"), list(f = V0$f01, k = "1", nm = "10"), list(f = V0$f10, k = "2", nm = "01"), list(f = V0$f00, k = c("1", "2"), nm = "11"))
fm <- lapply(fs, function(st) f_mkt(eo_f_eval(F, st$f, prm, sch$enhanced, fac, st$k))); names(fm) <- sapply(fs, `[[`, "nm")
wf <- list(`00` = (1 - dv$d1) * (1 - dv$d2), `10` = dv$d1 * (1 - dv$d2), `01` = (1 - dv$d1) * dv$d2, `11` = dv$d1 * dv$d2)
fe <- Reduce(`+`, lapply(names(wf), function(nm) fm[[nm]] * wf[[nm]]))
size_of <- function(pid) eo_size(p$NOEMP[match(pid, p$pid)])
X <- rbind(data.table(unit = "single", fpl_proj = dS$fpl_proj, has_offer = dS$elig_esi, b = sb, e = se),
           data.table(unit = "family", fpl_proj = hu$fpl_proj, has_offer = hu$offer1 | hu$offer2, b = fb, e = fe))
X[, new := pmax(0, e - b)][, above := fpl_proj >= 400]
r <- data.table(variant = variant, mode = mode, channel = chan, fixed_flat_shifters = fixsh, R0 = b$R, offers_lost_M = e$passes[.N, offers_lost_m],
                entrants_M = M(X$new), entrants_ge400_M = M(X[above == TRUE, new]), entrants_lt400_M = M(X[above == FALSE, new]),
                fam_entrants_M = M(X[unit == "family", new]), fam_entrants_ge400_M = M(X[unit == "family" & above == TRUE, new]),
                fam_no_offer_entrants_M = M(X[unit == "family" & !has_offer, new]), fam_no_offer_entrants_ge400_M = M(X[unit == "family" & !has_offer & above == TRUE, new]),
                fam_offer_entrants_ge400_M = M(X[unit == "family" & has_offer & above == TRUE, new]),
                single_entrants_ge400_M = M(X[unit == "single" & above == TRUE, new]),
                fam_no_offer_enh_mkt_M = M(X[unit == "family" & !has_offer, e]), fam_no_offer_base_mkt_M = M(X[unit == "family" & !has_offer, b]),
                fam_base_mkt_M = M(X[unit == "family", b]), fam_enh_mkt_M = M(X[unit == "family", e]),
                delta_ESI_fam_wmean = fd[type == "ESI", wmean], delta_MKT_fam_wmean = fd[type == "MKT", wmean],
                delta_ESI_fam_max = fd[type == "ESI", max], delta_MKT_fam_max = fd[type == "MKT", max],
                tau_G = unname(F$cal$tau["G"]), tau_B = unname(F$cal$tau["B"]),
                cap_EF1_share_pct = cp["EF1", "share_pct"], cap_mB_share_pct = cp["mB", "share_pct"], forced_hius = F$oa$forced,
                seconds = as.numeric(difftime(Sys.time(), t0, units = "secs")))
print(t(r))
fwrite(r, file.path(root, sprintf("choice_model/output/p4_t2b_diag_%s_%s.csv", variant, stamp)))
fwrite(rbind(fd, sd), file.path(root, sprintf("choice_model/output/p4_t2b_diag_%s_shifters_%s.csv", variant, stamp)))
fwrite(as.data.table(cp, keep.rownames = "alt"), file.path(root, sprintf("choice_model/output/p4_t2b_diag_%s_cap_%s.csv", variant, stamp)))
say("done in %.1f min", as.numeric(difftime(Sys.time(), t0, units = "mins")))
