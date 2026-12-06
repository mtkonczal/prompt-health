# =============================================================================
# t7c_glitch_cf.R (session 15, task t7c; ANALYSIS ONLY, nothing in choice_model/R is edited)
# Counterfactual: calibrate the glitch-world member shifters with an extra cell
# dimension "exposed" = HIU has a member the fix makes credit-eligible. Tests whether
# the segment-level misfit of the base (predicted uninsured 1.6M vs 0.51M observed among
# the 3.08M newly eligible) drives the over-response. fm_member_cells() is overridden
# in this script's session only (shared code untouched). Static (phi = 1), families only,
# comparable to the "Mode 1, static" row of t3 and to decomp fwd (outlay 9.28B).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/t7c_glitch_cf.R
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prog <- file.path(root, "choice_model/output/s15_t7c_cf_progress.txt")
say <- function(...) { m <- sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)); cat(m, "\n"); cat(m, "\n", file = prog, append = TRUE) }
cat("", file = prog)
prm <- cm_params_from_env(); sched <- applicable_pct_schedules(); cl <- sched$current_law_2026
prm_g <- prm; prm_g$family_glitch <- "1"
p <- readRDS(cm_base_file_from_env(root)); plans <- build_plan_designs(p, prm)
mode <- Sys.getenv("T7C_TYPES", "ESI,MCD")   # types whose shifter cells get the "exposed" dimension
ex_types <- strsplit(mode, ",")[[1]]

orig_cells <- fm_member_cells
fm_member_cells <- function(fam, prm) {
  hu <- fam$hiu; mem <- fam$mem
  hc <- data.table::copy(hu); mc <- data.table::copy(mem)
  pf <- prm; pf$family_glitch <- "0"
  fm_ptc_eligibility(hc, mc, pf)                     # the fix rule on copies
  exposed <- (hc$n_ptc_elig > hu$n_ptc_elig)         # HIU gains a credit-eligible member under the fix
  assign("exposed_flag", exposed, envir = globalenv())
  ex <- ifelse(exposed, "X", "n"); mex <- ex[mem$h]
  full <- paste(hu$fpl_band, hu$age_band, ex, sep = "|"); fpl <- paste(hu$fpl_band, ex, sep = "|")
  base_cells <- orig_cells(fam, prm)
  out <- list()
  for (t in setdiff(fm_types, "UN")) {
    if (!(t %in% ex_types)) { out[[t]] <- base_cells[[t]]; next }
    # counts of observed type-t members within the same exposed/non-exposed subset
    n_full <- c(tapply(mem$obs_type == t, full[mem$h], sum)); n_fpl <- c(tapply(mem$obs_type == t, fpl[mem$h], sum))
    out[[t]] <- unname(ifelse(unname(n_full[full]) >= prm$min_cell_n, full,
                       ifelse(unname(n_fpl[fpl]) >= prm$min_cell_n, fpl, "all")))
  }
  out
}
f_variant <- function(F, prm_x) { f <- F; f$fam <- F$fam; f$fam$hiu <- data.table::copy(F$fam$hiu); f$fam$mem <- data.table::copy(F$fam$mem); fm_ptc_eligibility(f$fam$hiu, f$fam$mem, prm_x); f }
fam_eval <- function(F) {
  fp <- fm_premiums(F$fam, prm, cl, factor = 1)
  fA <- fm_availability(F$fam, prm, fp); fA[cbind(seq_len(nrow(fA)), F$oa$idx)] <- TRUE
  if (isTRUE(prm$off_dominance)) fA[fp$ptc > 0 & F$fam$hiu$n_on == F$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  fP <- F$probs(fm_base_utility(F$fam, prm, fp, F$mom) + F$cal$shift, fA)
  H <- nrow(fp$C); CR <- matrix(0, H, length(fm_alts), dimnames = list(NULL, fm_alts))
  for (t in c("B", "S", "G")) { a <- paste0("m", t); CR[, a] <- pmax(fp$gross1[, a] - fp$C[, a], 0) }
  for (k in 1:2) for (t in c("B", "S", "G")) { a <- paste0("SM", k, t); CR[, a] <- pmax(fp$gross1[, a] - (fp$C[, a] - fp$C[, paste0("S", k)]), 0) }
  list(fP = fP, fp = fp, CR = CR)
}
say("setup families, glitch mode 1, exposed-cell types %s", mode)
F_g <- setup_families(p, prm_g, cl, plans)
F_f <- f_variant(F_g, prm)
say("calibrated; exposed HIUs (weighted persons) %.2fM", sum(F_g$fam$hiu$W[exposed_flag]) / 1e6)
eb <- fam_eval(F_g); es <- fam_eval(F_f)
enr <- function(F, e) fm_enrollment(F$fam, e$fP, F$tc)
d <- enr(F_f, es)$predicted - enr(F_g, eb)$predicted; names(d) <- fm_types
fw <- F_g$fam$hiu$W / F_g$fam$hiu$n_mod
out <- data.table(cells = mode, uninsured = d[["UN"]], nongroup = d[["MKT"]] + d[["OFF"]], marketplace = d[["MKT"]], outside = d[["OFF"]],
                  medicaid_chip = d[["MCD"]], employer = d[["ESI"]], outlay_B = sum(fw * (rowSums(es$fP * es$CR) - rowSums(eb$fP * eb$CR))) / 1e9)
# segment fit: predicted vs observed coverage among newly eligible persons under the baseline
mem <- F_f$fam$mem; ne <- mem$ptc_elig_m & !F_g$fam$mem$ptc_elig_m
ty <- function(F, e, t) { v <- numeric(nrow(F$fam$mem)); for (a in fm_alts) v <- v + e$fP[F$fam$mem$h, a] * (fm_member_type(a, fm_member_cover(F$fam$mem, a)) == t); v }
seg <- rbindlist(lapply(fm_types, function(t) data.table(type = t, observed = sum(mem$wgt[ne & mem$obs_type == t]) / 1e6,
                 base_pred = sum(mem$wgt[ne] * ty(F_g, eb, t)[ne]) / 1e6, scen_pred = sum(mem$wgt[ne] * ty(F_f, es, t)[ne]) / 1e6)))
print(out, digits = 3); print(seg, digits = 3)
fwrite(out, sprintf("choice_model/output/s15_t7c_cf_%s.csv", gsub(",", "", mode))); fwrite(seg, sprintf("choice_model/output/s15_t7c_cf_seg_%s.csv", gsub(",", "", mode)))
say("done")
