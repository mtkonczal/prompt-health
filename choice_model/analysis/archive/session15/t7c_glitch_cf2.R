# =============================================================================
# t7c_glitch_cf2.R (session 15, task t7c; ANALYSIS ONLY, shared code untouched)
# Cheap segment recalibration: add ESI and MCD member shifters for "exposed" HIUs (HIU with a
# member the fix makes credit-eligible) so predicted ESI and MCD person counts among exposed
# HIUs equal the observed (adjusted CPS) counts in the glitch baseline; the same shifters are
# kept in the fix scenario. Static (phi = 1), families only; compare "decomp fwd" (outlay 9.28B,
# UN -0.865, ng +1.142, ESI -0.748, MCD +0.471).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/t7c_glitch_cf2.R
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prog <- file.path(root, "choice_model/output/s15_t7c_cf2_progress.txt")
say <- function(...) { m <- sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), sprintf(...)); cat(m, "\n"); cat(m, "\n", file = prog, append = TRUE) }
cat("", file = prog)
prm <- cm_params_from_env(); sched <- applicable_pct_schedules(); cl <- sched$current_law_2026
prm_g <- prm; prm_g$family_glitch <- "1"
p <- readRDS(cm_base_file_from_env(root)); plans <- build_plan_designs(p, prm)
f_variant <- function(F, prm_x) { f <- F; f$fam <- F$fam; f$fam$hiu <- data.table::copy(F$fam$hiu); f$fam$mem <- data.table::copy(F$fam$mem); fm_ptc_eligibility(f$fam$hiu, f$fam$mem, prm_x); f }
fam_eval <- function(F, Sh) {
  fp <- fm_premiums(F$fam, prm, cl, factor = 1)
  fA <- fm_availability(F$fam, prm, fp); fA[cbind(seq_len(nrow(fA)), F$oa$idx)] <- TRUE
  if (isTRUE(prm$off_dominance)) fA[fp$ptc > 0 & F$fam$hiu$n_on == F$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  fP <- F$probs(fm_base_utility(F$fam, prm, fp, F$mom) + F$cal$shift + Sh, fA)
  H <- nrow(fp$C); CR <- matrix(0, H, length(fm_alts), dimnames = list(NULL, fm_alts))
  for (t in c("B", "S", "G")) { a <- paste0("m", t); CR[, a] <- pmax(fp$gross1[, a] - fp$C[, a], 0) }
  for (k in 1:2) for (t in c("B", "S", "G")) { a <- paste0("SM", k, t); CR[, a] <- pmax(fp$gross1[, a] - (fp$C[, a] - fp$C[, paste0("S", k)]), 0) }
  list(fP = fP, fp = fp, CR = CR)
}
say("setup families, glitch mode 1 (standard cells)")
F_g <- setup_families(p, prm_g, cl, plans); F_f <- f_variant(F_g, prm)
hu <- F_g$fam$hiu; mem <- F_g$fam$mem
exposed <- F_f$fam$hiu$n_ptc_elig > hu$n_ptc_elig
say("exposed HIUs %.2fM persons", sum(hu$W[exposed]) / 1e6)
tgt <- sapply(c("ESI", "MCD"), function(t) sum(mem$wgt[exposed[mem$h] & mem$obs_type == t])) / 1e6
say("targets among exposed HIUs (M persons): ESI %.3f, MCD %.3f", tgt[["ESI"]], tgt[["MCD"]])
d <- c(ESI = 0, MCD = 0)
shiftx <- function(d) (F_g$tc$N$ESI * d[["ESI"]] + F_g$tc$N$MCD * d[["MCD"]]) * as.numeric(exposed)
# fixed point on the two intercepts (base world, standard fam_eval availability)
for (it in 1:400) {
  e <- fam_eval(F_g, shiftx(d))
  pr <- sapply(c("ESI", "MCD"), function(t) sum((rowSums(e$fP * F_g$tc$W[[t]]))[exposed])) / 1e6
  r <- log(tgt) - log(pr)
  if (it %% 10 == 1) say("it %d  ESI pred %.3f (d %.1f)  MCD pred %.3f (d %.1f)", it, pr[["ESI"]], d[["ESI"]], pr[["MCD"]], d[["MCD"]])
  if (max(abs(r)) < 1e-4) { say("converged it %d: ESI pred %.4f MCD pred %.4f", it, pr[["ESI"]], pr[["MCD"]]); break }
  d <- d + 0.25 * r / (prm$beta * 1.5 * 0.5)   # damped (the undamped step oscillated)
}
Sh <- shiftx(d); eb <- fam_eval(F_g, Sh); es <- fam_eval(F_f, Sh)
enr <- function(F, e) fm_enrollment(F$fam, e$fP, F$tc)
dd <- enr(F_f, es)$predicted - enr(F_g, eb)$predicted; names(dd) <- fm_types
fw <- hu$W / hu$n_mod
out <- data.table(variant = "exposed ESI+MCD intercepts", d_ESI = d[["ESI"]], d_MCD = d[["MCD"]], uninsured = dd[["UN"]], nongroup = dd[["MKT"]] + dd[["OFF"]],
                  marketplace = dd[["MKT"]], outside = dd[["OFF"]], medicaid_chip = dd[["MCD"]], employer = dd[["ESI"]],
                  outlay_B = sum(fw * (rowSums(es$fP * es$CR) - rowSums(eb$fP * eb$CR))) / 1e9)
ne <- F_f$fam$mem$ptc_elig_m & !mem$ptc_elig_m
ty <- function(F, e, t) { v <- numeric(nrow(F$fam$mem)); for (a in fm_alts) v <- v + e$fP[F$fam$mem$h, a] * (fm_member_type(a, fm_member_cover(F$fam$mem, a)) == t); v }
seg <- rbindlist(lapply(fm_types, function(t) data.table(type = t, observed = sum(mem$wgt[ne & mem$obs_type == t]) / 1e6,
                 base_pred = sum(mem$wgt[ne] * ty(F_g, eb, t)[ne]) / 1e6, scen_pred = sum(mem$wgt[ne] * ty(F_f, es, t)[ne]) / 1e6)))
print(out, digits = 3); print(seg, digits = 3)
fwrite(out, "choice_model/output/s15_t7c_cf2.csv"); fwrite(seg, "choice_model/output/s15_t7c_cf2_seg.csv")
say("done")
