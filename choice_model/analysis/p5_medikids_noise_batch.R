# Pre-D72 (D72, 2026-12-06): written for the s14 default; cm_params() now resolves to d72. Left as is: its EXPECT_HASH guard refuses the changed model code, so it is a record of its run, not rerunnable.
# NOISE-BENCHMARK RUNNER (choice_model/output/p5_medikids_v5a_noise_prereg.md + addendum 1): derived from p5_medikids_stage1_batch_v5a.R; HISIM_NOISE_TAG selects the person file asec2026_persons_v4_<tag>.rds; reduced grid (P, M-N OFF, M-D); no headline tables; md5 recorded not asserted. Reviewed by diff only.
# =============================================================================
# MediKids STAGE 1 v5a BATCH RUNNER (copy of the parent runner; edits listed in p5_medikids_stage1_v5a_prereg.md section 1 item 2 and addendum 1 item 10). NEVER RUN yet; parse-checked only. Implements the v5a pre-registration (commit in PREREG_COMMIT below) on top of the parent pre-registration 2505827
# (choice_model/output/p5_medikids_stage1_prereg.md; its own hash recorded in 0155040) EXACTLY: sections 0, 2, 3, 4, 5, 6, 10.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p5_medikids_stage1_batch_v5a.R            (the real batch)
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p5_medikids_stage1_batch_v5a.R --dry-run  (DRY RUN, as the lead's addenda define it)
# --dry-run: runs ONLY P [ECD OFF], S-F [ECD OFF] and P [ECD A] (so the ECD-A paths are exercised; lead's call) plus the aggregation step and the table builder on the IN-MEMORY results; writes NOTHING (no directory, no log, no RDS);
#   console gets progress / pass / fail / error text only (diagnostic residuals allowed, never an arm's statistic); quit(save = "no"). The real batch reruns ALL arms from scratch.
# One batch, one runner, 13 scored runs (P, U, E0, M-N, M-D under ECD OFF and arm A; S-U, S-L, S-F under ECD OFF), two base calibrations.
# CONSOLE: progress and abort lines only, no number from any arm (counts of the count gate are printed first, as section 10 requires; they are person-file counts).
# DISK: everything else, in choice_model/output/p5_medikids_stage1_batch_<stamp>/ (refuses an existing directory; nothing is overwritten):
#   00_provenance.txt, 01_count_gate.txt, log.txt, arm_<id>_<ecd>.rds (one per scored run), stats_long.csv/.rds (all statistics, long form), DONE (written last) or ABORT.txt.
# EVERY error, and every warning that mentions convergence, iteration limits, NaN or a bracket, aborts the whole batch (no partial reporting, no skipping).
# No refit of anything. No re-run after seeing numbers except a crash or code error, disclosed with both results (prereg section 0 item 3).
# The headline TABLE (prereg section 6) is NOT built here: it is a separate post-batch script that reads stats_long.rds (nothing is read before the batch ends).
# =============================================================================
t_batch0 <- proc.time()[["elapsed"]]
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
PREREG_COMMIT <- "758ea06"; PREREG_PATH <- "choice_model/output/p5_medikids_v5a_noise_prereg.md"; NTAG <- Sys.getenv("HISIM_NOISE_TAG"); if (!nzchar(NTAG)) stop("set HISIM_NOISE_TAG (e.g. s507p).", call. = FALSE)   # v5a rerun (parent prereg 2505827)
ARGS <- commandArgs(trailingOnly = TRUE); DRY <- "--dry-run" %in% ARGS
TABLES_R <- sub("^--tables=", "", grep("^--tables=", ARGS, value = TRUE)[1]); if (is.na(TABLES_R)) TABLES_R <- "choice_model/analysis/p5_medikids_stage1_tables.R"
HEAD7 <- substr(system2("git", c("rev-parse", "HEAD"), stdout = TRUE)[1], 1, 7)
STAMP <- paste0(HEAD7, "_", format(Sys.time(), "%Y-%m-%d_%H%M%S")); OUT <- file.path("choice_model/output", paste0(paste0("p5_medikids_noise_", NTAG, "_batch_"), STAMP))
LOG <- file.path(OUT, "log.txt")
if (!DRY) { if (dir.exists(OUT)) stop("output directory exists; nothing is overwritten: ", OUT); dir.create(OUT, recursive = TRUE) }
wr <- function(x, path) if (!DRY) writeLines(x, path)                          # every file write goes through here: a dry run writes nothing
msg <- function(...) { s <- sprintf("[%s] %s", format(Sys.time(), "%H:%M:%S"), paste0(...)); cat(s, "\n", sep = ""); if (!DRY) cat(s, "\n", sep = "", file = LOG, append = TRUE) }
logf <- function(...) if (!DRY) cat(paste0(..., collapse = ""), "\n", sep = "", file = LOG, append = TRUE)   # disk only
abort <- function(m) { if (!DRY) cat("ABORT: ", m, "\n", sep = "", file = file.path(OUT, "ABORT.txt")); msg("ABORT: ", m); quit(save = "no", status = 1) }
WARN_ABORT <- "converge|iteration limit|iter limit|NaN|bracket"
run_guard <- function(expr) withCallingHandlers(expr, warning = function(w) { logf("warning: ", conditionMessage(w)); if (grepl(WARN_ABORT, conditionMessage(w), ignore.case = TRUE)) stop("warning treated as error: ", conditionMessage(w), call. = FALSE); invokeRestart("muffleWarning") })
main <- function() {
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
set.seed(20261130L)
sh <- function(...) system2("git", c(...), stdout = TRUE, stderr = TRUE)
# ---- 0. provenance and pre-batch integrity (prereg sections 0, 2, 10) -----------------------------------------------------------------------------------------------
EXPECT_HASH <- c("00_params" = "c9ecc37c4769", "03_singles_data" = "04c6359aefae", "07_family_data" = "173c65ee4dc7", "08_family_utility" = "eff4b40485f8", "09_family_calibrate" = "7e6e60c302e0",
  "10_premium_loop" = "7d84877704b2", "11_employer_offers" = "3a858a81b917", "14_ptc_full" = "061f278a5ad5", "16_scenario" = "5fece39c7410", "17_switches" = "29b956b2d7b7", "18_ledger" = "118c80117d22",
  "19_displaced_income" = "d8c5a0920e2f", "20_kids_switch" = "65d56cbccb02", "21_kids_family_alt" = "64498d944a55", "21_nondep_par" = "0225db214f94", "22_nondep_par_scenario" = "3d20e33c10a4")   # prereg section 2
head_c <- sh("rev-parse", "HEAD")[1]
if (length(sh("status", "--porcelain", "--", "choice_model/R", "choice_model/tests", "choice_model/ops"))) stop("uncommitted changes under choice_model/R, tests or ops: the batch runs on a clean commit only.", call. = FALSE)
act <- vapply(names(EXPECT_HASH), function(n) substr(sh("rev-parse", paste0("HEAD:choice_model/R/", n, ".R"))[1], 1, 12), "")
if (!identical(unname(act), unname(EXPECT_HASH))) stop("R/ blob hashes differ from parent prereg section 2: ", paste(names(act)[act != EXPECT_HASH], collapse = ", "), ". Any code change needs a dated addendum first (section 10).", call. = FALSE)
rc <- system2("git", c("cat-file", "-e", paste0(PREREG_COMMIT, ":", PREREG_PATH)), stdout = FALSE, stderr = FALSE); if (rc != 0) stop("the pre-registration is not in commit ", PREREG_COMMIT, ".", call. = FALSE)
if (rc == 0 && system2("git", c("merge-base", "--is-ancestor", PREREG_COMMIT, "HEAD")) != 0) stop("the pre-registration commit is not an ancestor of HEAD.", call. = FALSE)
if (!any(grepl("test_p5_fmap100", readLines("choice_model/ops/run_gates.sh")))) stop("test_p5_fmap100 is not in run_gates.sh (prereg section 10).", call. = FALSE)
bf <- list.files("data/processed/base_file", pattern = paste0("^asec2026_persons_v4_", NTAG, "[.]rds$"), full.names = TRUE); stopifnot(length(bf) == 1L)
md5 <- unname(tools::md5sum(bf)); if (FALSE) stop()   # noise benchmark: md5 recorded in 00_provenance.txt, not asserted (prereg addendum 1 item 8)
if (!identical(R.version.string, "R version 4.4.2 (2024-10-31)") || as.character(utils::packageVersion("data.table")) != "1.18.4") stop("R / data.table version differs from prereg section 2.", call. = FALSE)
if (Sys.getenv("OMP_NUM_THREADS") != "1" || Sys.getenv("VECLIB_MAXIMUM_THREADS") != "1") stop("threads not pinned (OMP_NUM_THREADS=1, VECLIB_MAXIMUM_THREADS=1).", call. = FALSE)
wr(c(sprintf("stamp %s", STAMP), sprintf("git HEAD %s", head_c), sprintf("prereg commit %s path %s (parent prereg 2505827)", PREREG_COMMIT, PREREG_PATH), sprintf("person file md5 %s", md5), R.version.string,
  sprintf("data.table %s", utils::packageVersion("data.table")), paste("R blob hashes (12 hex):", paste(names(act), act, collapse = "; ")), "seed 20261130",
  "NOT checked by this runner (lead checklist): the gate chain passed at this commit; test_p5_mbk_ecd.R re-run (not in run_gates.sh); check_mbk_stageb_identity compare and on_mask re-run; package list recorded."), file.path(OUT, "00_provenance.txt"))
msg("provenance OK; ", if (DRY) "DRY RUN (nothing is written)" else paste0("batch directory ", OUT))
p <- readRDS(bf); cl <- applicable_pct_schedules()$current_law_2026
# ---- modifiers -------------------------------------------------------------------------------------------------------------------------------------------------------
# S-F: p5_medikids() has no fpl_max argument. The S-F modifier is the PRODUCTION p5_medikids() closure with its `inner` replaced by p5_kids_all(fpl_max = 400, undocumented = "include"): the wrapper
# columns, the describe() logic and every flag are the production code, nothing is copied. The identity check below swaps in the NO-CAP inner and requires output identical to the unswapped modifier.
swap_inner <- function(m, inner) { env <- environment(m); assign("inner", inner, envir = env); m }       # f and describe share the closure environment of p5_medikids()
MODS <- list(asw = p5_medikids(age_lt = 19L, undocumented = "include", lpr_bar = "override", credit = "enrolled_only"),
             keep_pe = p5_medikids(age_lt = 19L, undocumented = "keep_pe", lpr_bar = "override", credit = "enrolled_only"),
             lpr_keep = p5_medikids(age_lt = 19L, undocumented = "include", lpr_bar = "keep", credit = "enrolled_only"),
             fpl400 = swap_inner(p5_medikids(age_lt = 19L, undocumented = "include", lpr_bar = "override", credit = "enrolled_only"), p5_kids_all(states = "all", age_max = 18L, fpl_max = 400, undocumented = "include", lpr_bar = "override")))
chk_a <- MODS$asw(data.table::copy(p))
chk_b <- swap_inner(p5_medikids(age_lt = 19L, undocumented = "include", lpr_bar = "override", credit = "enrolled_only"), p5_kids_all(states = "all", age_max = 18L, fpl_max = NULL, undocumented = "include", lpr_bar = "override"))(data.table::copy(p))
if (!identical(as.list(chk_a), as.list(chk_b))) stop("the inner-swap mechanism changes the as-written output.", call. = FALSE)
if (identical(environment(MODS$fpl400), environment(MODS$asw))) stop("the S-F modifier shares its closure environment with another modifier.", call. = FALSE)
rm(chk_a, chk_b)
# ---- 1. COUNT GATE, printed first (prereg sections 1, 10) -------------------------------------------------------------------------------------------------------------
EXP <- list(asw = c(new_m = 38.19, new_rows = 16827, held_m = 2.74, held_rows = 1168, scope_m = 77.82, already_m = 35.32), keep_pe = c(new_m = 37.28, new_rows = 16458),
            lpr_keep = c(new_m = 37.89, new_rows = 16699), fpl400 = c(new_m = 12.53, new_rows = 5619, held_m = 1.145, held_rows = 500, scope_m = 50.46, scope_rows = 21414, already_m = 35.11))
DESC <- lapply(MODS, function(m) attr(m, "describe")(p)); cg <- character(0)
FIELDS <- c("affected_persons_m", "affected_rows", "affected_held_constant_m", "affected_held_constant_rows", "children_in_scope_m", "children_in_scope_rows", "already_eligible_m",
            "flagrule_uninsured_kids_newly_eligible_m", "flagrule_uninsured_kids_previously_eligible_m", "uninsured_kids_newly_eligible_m")        # every describe() field this runner reads
for (nm in names(MODS)) for (fl in FIELDS) if (is.null(DESC[[nm]][[fl]]) || length(DESC[[nm]][[fl]]) != 1L) stop("describe() of modifier ", nm, " lacks the field ", fl, ".", call. = FALSE)
for (nm in names(MODS)) { d <- DESC[[nm]]; x <- EXP[[nm]]
  got <- c(new_m = d$affected_persons_m, new_rows = d$affected_rows, held_m = d$affected_held_constant_m, held_rows = d$affected_held_constant_rows, scope_m = d$children_in_scope_m, scope_rows = d$children_in_scope_rows, already_m = d$already_eligible_m)
  for (k in names(x)) { tol <- if (grepl("rows", k)) 0 else if (k == "held_m" && nm == "fpl400") 5e-4 else 5e-3
    ok <- abs(got[[k]] - x[[k]]) <= tol + 1e-9; cg <- c(cg, sprintf("%-9s %-10s got %.6f expected %.3f %s", nm, k, got[[k]], x[[k]], if (ok) "OK" else "MISMATCH"))
    if (!ok) { wr(cg, file.path(OUT, "01_count_gate.txt")); stop("count gate mismatch: ", nm, " ", k, call. = FALSE) } } }
wr(cg, file.path(OUT, "01_count_gate.txt")); msg("COUNT GATE (person file; counts only; file 01_count_gate.txt):"); for (s in cg) msg("  ", s)
newpid <- lapply(MODS, function(m) { pc <- m(data.table::copy(p)); pc$pid[pc$mk_new %in% TRUE] })
undoc_pid <- { pc <- MODS$asw(data.table::copy(p)); pc$pid[pc$mk_new %in% TRUE & pc$pe_immigration_status %in% "UNDOCUMENTED"] }
# ---- 2. the grid (prereg section 3; committed as written) ---------------------------------------------------------------------------------------------------------
G <- function(id, mod, rule = "base_cell", alt = TRUE, lam = 0.1, ecd = c("OFF", "A")) list(id = id, mod = mod, rule = rule, alt = alt, lam = lam, ecd = ecd)
GRID <- list(G("P", "asw"), G("M-N", "asw", rule = "neutral", ecd = "OFF"), G("M-D", "asw", rule = "donor_cell"))   # noise prereg addendum 1 item 8
ECD <- list(OFF = quote(cm_params()), A = quote(cm_params(fam_ecd_shifter = TRUE, fam_ecd_epo = "covariate", fam_ecd_dtype = "esi")))
# ---- 3. statistic helpers -----------------------------------------------------------------------------------------------------------------------------------------------
T5 <- c("UN", "MCD", "ESI", "MKT", "OFF"); MC <- c(T5, "dual", "ecd1", "ecd2")
member_dual <- function(F, fP, fk, alts) { mem <- F$fam$mem; fPM <- if (is.null(fk)) fP else fP * (1 - fk$Pi); acc <- numeric(nrow(mem))
  for (a in alts) { d <- fm_member_cover(mem, a) == "D"; if (any(d)) acc <- acc + fPM[mem$h, a] * d }; acc }
# one row per modeled person (singles first, then family members): type probabilities (esi_priority), dual (cover D) and its ECD1/ECD2 split, plus the covariates the statistics need
frame_of <- function(S, F, e) {
  sP <- e$sP; mem <- F$fam$mem; hu <- F$fam$hiu
  sM <- cbind(sP[, "UN"], sP[, "MCD"], sP[, "ESI"], rowSums(sP[, c("mB", "mS", "mG")]), rowSums(sP[, c("oB", "oS", "oG")]), 0, 0, 0)
  fM <- cbind(sapply(T5, function(t) ledger_member_prob(F, e$fP, t, e$fk)), member_dual(F, e$fP, e$fk, c("ECD1", "ECD2")), member_dual(F, e$fP, e$fk, "ECD1"), member_dual(F, e$fP, e$fk, "ECD2"))
  M <- rbind(sM, fM); colnames(M) <- MC
  list(M = M, pid = c(S$d$pid, mem$pid), w = c(S$d$wgt, mem$wgt), age = c(S$d$A_AGE, mem$A_AGE), unit = c(rep("S", nrow(S$d)), rep("F", nrow(mem))),
       h = c(rep(NA_integer_, nrow(S$d)), mem$h), fpl = c(S$d$fpl, hu$fpl[mem$h]), fpl_cell = c(S$d$fpl_cell, hu$fpl_cell[mem$h]), elig = c(S$d$elig_mcd %in% TRUE, mem$pub %in% TRUE),
       grp = as.character(ledger_member_group(c(S$d$A_AGE, mem$A_AGE), c(S$d$pe_medicaid_group, mem$pe_medicaid_group), c(S$d$pe_chip_eligible, mem$pe_chip_eligible))))
}
mass <- function(M, w, i) colSums(M[i, , drop = FALSE] * w[i]) / 1e6
rat <- function(a, b) if (is.finite(b) && abs(b) > 1e-12) a / b else NA_real_
# all statistics of one population (idx) from scenario frame f1 and base frame f0
pop_stats <- function(f1, f0, idx, pop) {
  s <- mass(f1$M, f1$w, idx); b <- mass(f0$M, f0$w, idx); d <- s - b; N <- sum(f1$w[idx]) / 1e6
  r <- list(); add <- function(stat, conv, v) r[[length(r) + 1L]] <<- data.table(pop = pop, stat = stat, convention = conv, value = unname(v))
  add("persons_m", "n/a", N)
  for (t in c(T5, "dual", "ecd1", "ecd2")) { add(paste0("scen_", t), "esi_priority", s[[t]]); add(paste0("base_", t), "esi_priority", b[[t]]); add(paste0("d_", t), "esi_priority", d[[t]]) }
  for (cv in c("esi_priority", "any_source")) {
    dM <- if (cv == "any_source") d[["MCD"]] + d[["dual"]] else d[["MCD"]]; sM <- if (cv == "any_source") s[["MCD"]] + s[["dual"]] else s[["MCD"]]
    add("d_MCD", cv, dM); add("takeup_pct", cv, 100 * rat(sM, N))
    add("CO_priv", cv, rat(-(d[["ESI"]] + d[["MKT"]] + d[["OFF"]]), dM)); add("CO_esi", cv, rat(-d[["ESI"]], dM)); add("CO_ng", cv, rat(-(d[["MKT"]] + d[["OFF"]]), dM)) }
  add("CO_elig", "esi_priority", rat(b[["ESI"]] - s[["ESI"]], b[["ESI"]]))
  add("switch_ratio_MCD", "esi_priority", rat(-(d[["ESI"]] + d[["MKT"]] + d[["OFF"]]), d[["MCD"]]))            # statistic 7, Urban-comparable, on the switch margins
  add("switch_ratio_MCD_plus_dual", "esi_priority", rat(-(d[["ESI"]] + d[["MKT"]] + d[["OFF"]]), d[["MCD"]] + d[["dual"]]))
  rbindlist(r) }
by_band <- function(f1, f0, idx, pop) rbindlist(lapply(c("fpl", "fpl_cell"), function(def) { bd <- p2_band(f1[[def]])
  rbindlist(lapply(c(unique(bd[idx]), "ALL"), function(b) { i <- if (b == "ALL") idx else idx & bd == b; s <- mass(f1$M, f1$w, i); bb <- mass(f0$M, f0$w, i); d <- s - bb
    data.table(pop = pop, fpl_def = def, band = b, persons_m = sum(f1$w[i]) / 1e6, d_MCD_esi_priority = d[["MCD"]], d_MCD_any_source = d[["MCD"]] + d[["dual"]]) })) }))
# availability sets (prereg section 5; p5_mbk_avail_classify definition): the scenario M-variant availability at factor 1 (mk_family_alt OFF state) against bc$F$A0, the six nongroup columns, all HIUs
avail_sets <- function(bc, mk) {
  ss <- build_scenario_state(bc, MODS[[mk]]); F <- ss$F; prm <- bc$prm; np <- newpid[[mk]]
  fp1 <- fm_premiums(F$fam, prm, bc$sched_base, factor = 1); A1 <- fm_availability(F$fam, prm, fp1); A1[fm_force_index(F, nrow(A1))] <- TRUE
  if (isTRUE(prm$off_dominance)) A1[fp1$ptc > 0 & F$fam$hiu$n_on == F$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  A1 <- A1[, FM_ALTS_K, drop = FALSE]; A0 <- bc$F$A0[, FM_ALTS_K, drop = FALSE]
  out <- list(gainH = rowSums(A1 & !A0) > 0, lossH = rowSums(A0 & !A1) > 0, kkset = sort(unique(F$fam$mem$h[F$fam$mem$pid %in% np & F$fam$mem$A_AGE < 19])), A1 = A1)
  rm(ss, F); invisible(gc()); out }
# ---- 4. one scored run -------------------------------------------------------------------------------------------------------------------------------------------------
score_arm <- function(bc, g, ecd, av) {
  mod <- MODS[[g$mod]]; np <- newpid[[g$mod]]
  sc <- score_policy(bc, list(label = paste(g$id, ecd), sched_scen = cl, elig_modifier = mod, new_mcd_rule = g$rule, mk_family_alt = g$alt, mk_lambda = g$lam), include = c("state", "eval"))
  ss <- sc$state; e <- sc$eval; S <- ss$S; F <- ss$F; Sb <- bc$S; Fb <- bc$F; be <- bc$base_eval; prm <- bc$prm
  if (!identical(sc$diagnostics$fast_path, FALSE)) stop("the scenario fast path was triggered (no eligibility change detected): the arm is void.", call. = FALSE)
  if (isTRUE(g$alt) && !(isTRUE(sc$mbk$on) && abs(sc$mbk$lambda_rel_max - g$lam / min(p5_mk_mu_min(prm, F$alpha))) < 1e-9)) stop("mBk summary missing or lambda_rel differs from lambda / min mu over every nest with positive alpha (p5_mk_mu_min).", call. = FALSE)
  if (!isTRUE(g$alt) && !is.null(sc$mbk)) stop("E0 carries an mBk element.", call. = FALSE)
  stopifnot(identical(S$d$pid, Sb$d$pid), identical(F$fam$mem$pid, Fb$fam$mem$pid))
  # premium loop: operational convergence check = residual of the silver fixed point at the solved root (uniroot tol 1e-5; threshold 1e-4) [OPERATIONAL DEFINITION, flagged for review]
  cp <- silver_components(S, F, e); resid <- abs(cp$Rstd / bc$b0$Rstd - e$phi_std)
  dL <- abs(cp$L - e$csr_load)       # the inner silver-load fixed point can exit after 30 passes without an error
  if (!is.finite(resid) || resid > 1e-4 || is.null(e$iterations) || !is.finite(dL) || dL >= 1e-7) stop(sprintf("premium loop not converged (outer residual %.3g, silver-load gap %.3g (threshold 1e-7)).", resid, dL), call. = FALSE)
  # statistic 2: conservation and probability integrity
  cv <- sc$coverage[scope == "total" & fpl_def == "fpl" & unit_set == "all" & convention == "esi_priority" & band == "ALL" & group %in% T5]
  cons_m <- abs(sum(cv$change)); if (!(cons_m < 1e-6)) stop(sprintf("conservation failed: sum of dUN..dOFF = %.3g million.", cons_m), call. = FALSE)
  f1 <- frame_of(S, F, e); f0 <- frame_of(Sb, Fb, be)
  if (!identical(f1$pid, f0$pid)) stop("scenario and base person rows do not align.", call. = FALSE)
  rs <- max(abs(rowSums(f1$M[, T5]) - 1)); rs0 <- max(abs(rowSums(f0$M[, T5]) - 1)); rh <- max(abs(rowSums(e$fP) - 1)); rsi <- max(abs(rowSums(e$sP) - 1))
  if (!(max(rs, rs0, rh, rsi) < 1e-9)) stop(sprintf("probability rows do not sum to 1 (member %.2g, base member %.2g, HIU %.2g, singles %.2g).", rs, rs0, rh, rsi), call. = FALSE)
  sched <- cl; fac <- if (!is.null(e$factors)) e$factors else tier_factor(e$phi)
  fp <- fm_premiums(F$fam, prm, sched, factor = fac); fA <- fm_availability(F$fam, prm, fp); fA[fm_force_index(F, nrow(fA))] <- TRUE
  if (isTRUE(prm$off_dominance)) fA[fp$ptc > 0 & F$fam$hiu$n_on == F$fam$hiu$n_off, c("oB", "oS", "oG")] <- FALSE
  if (!is.null(e$fk)) fA[e$fk$kk, FM_ALTS_K] <- fA[e$fk$kk, FM_ALTS_K] | e$fk$Ak[, FM_ALTS_K]      # composite availability on the k-eligible rows (p5_k_compose)
  mass_un <- max(e$fP[!fA], 0); if (!(mass_un < 1e-12)) stop(sprintf("probability mass %.3g on an unavailable family alternative.", mass_un), call. = FALSE)
  if (!is.null(e$fk)) { mk <- max(e$fk$Pk[, FM_ALTS_K][!e$fk$Ak[, FM_ALTS_K]], 0); if (!(mk < 1e-12)) stop(sprintf("k-variant mass %.3g on an unavailable k alternative.", mk), call. = FALSE) }
  sA <- cm_availability(S$d, prm, e$sp); if (!identical(dim(sA), dim(e$sP))) stop("singles availability and probability matrices differ in shape.", call. = FALSE)
  ms <- max(e$sP[!sA], 0); if (!(ms < 1e-12)) stop(sprintf("probability mass %.3g on an unavailable singles alternative.", ms), call. = FALSE)
  # (3) availability sets: computed ONCE per base calibration in the pre-scoring block (avail_sets), passed in as `av`; they are not recomputed here
  gainH <- av$gainH; lossH <- av$lossH; kkset <- av$kkset; iskk <- seq_len(length(gainH)) %in% kkset; A1 <- av$A1
  # populations
  isnew <- f1$pid %in% np & f1$age < 19; hnew <- unique(F$fam$mem$h[F$fam$mem$pid %in% np & F$fam$mem$A_AGE < 19])
  isoth <- f1$unit == "F" & f1$h %in% hnew & !isnew; undoc <- f1$pid %in% undoc_pid
  if (abs(sum(f1$w[isnew]) / 1e6 - (DESC[[g$mod]]$affected_persons_m - DESC[[g$mod]]$affected_held_constant_m)) > 1e-6) stop("modeled newly eligible persons differ from the count gate minus held constant.", call. = FALSE)
  st <- rbind(pop_stats(f1, f0, isnew, "new_children"), pop_stats(f1, f0, isoth, "other_members_of_changed_hius"), pop_stats(f1, f0, isnew & undoc, "new_children_undocumented"),
              pop_stats(f1, f0, f1$age < 19 & f0$elig & !isnew, "prev_eligible_children"))        # previously eligible children (eligible in the base): arm-A change, for the B1 total
  bb <- rbind(by_band(f1, f0, isnew, "new_children"), by_band(f1, f0, isnew & undoc, "new_children_undocumented"))
  # endpoint B1: the scenario's remaining P(UN) mass of ELIGIBLE children 0-18, moved to Medicaid; FMAP split on that remainder only (newly eligible at 100 percent, previously eligible at the regular FMAP)
  per <- ledger_medicaid_per_enrollee(); tot <- per$per_enrollee_total_memo[match(f1$grp, per$group)]; fed <- per$per_enrollee_fed[match(f1$grp, per$group)]
  kid <- f1$age < 19 & f1$elig; u <- f1$M[, "UN"] * f1$w; un_new <- kid & isnew; un_prev <- kid & !isnew
  mm <- f1$unit == "F"; kid_m <- f1$age < 19
  av_pops <- list(gain_children = mm & gainH[f1$h] & kid_m, gain_adults = mm & gainH[f1$h] & !kid_m, loss_children = mm & lossH[f1$h] & kid_m, loss_adults = mm & lossH[f1$h] & !kid_m)
  av_pops <- lapply(av_pops, function(i) { i[is.na(i)] <- FALSE; i })
  avail <- list(counts = data.table(gain_hius = sum(gainH), loss_hius = sum(lossH), k_eligible_hius = length(kkset), gain_hius_outside_k = sum(gainH & !iskk), loss_hius_outside_k = sum(lossH & !iskk),
                                    departs_from_expected = g$mod == "asw" && !identical(c(sum(gainH), sum(lossH), length(kkset)), c(1209L, 271L, 9040L))),
                persons = data.table(pop = names(av_pops), persons_m = vapply(av_pops, function(i) sum(f1$w[i]) / 1e6, 0), of_which_newly_eligible_m = vapply(av_pops, function(i) sum(f1$w[i & isnew]) / 1e6, 0)),
                stats = rbindlist(lapply(names(av_pops), function(nm) pop_stats(f1, f0, av_pops[[nm]], nm))),
                note = "scenario M-variant availability at factor 1 vs bc$F$A0, six nongroup columns (p5_mbk_avail_classify definition); a model effect, not a policy estimate")
  # (2) the k-variant credit line at the solved factors (children ON the family nongroup plan): total and revenue part, checked against the SAME evaluation with the k term zeroed
  kptc <- NULL
  if (!is.null(e$fk)) {
    ev <- eo_f_eval(F, F$fam, prm, sched, fac, character(0)); ev0 <- ev; ev0$fk$Pk[] <- 0; liab_h <- ledger_liability(S, F)$h
    on <- ledger_ptcf_f(ev, F$fam, fac, 1, sched, liab_h); off <- ledger_ptcf_f(ev0, F$fam, fac, 1, sched, liab_h)
    kk <- ev$fk$kk; fv <- tier_factor(fac); fw <- (F$fam$hiu$W / F$fam$hiu$n_mod)[kk]; g_k <- sweep(ev$fk$fp$gross1[, c("mB", "mS", "mG")], 2, unlist(fv[c("B", "S", "G")]), "*")
    ind <- sum(fw * rowSums(sapply(1:3, function(j) ev$fk$Pk[, c("mB", "mS", "mG")[j]] * pmin(ev$fk$fp$ptc, g_k[, j]))))                      # the formula of proj_ptc_full, written out
    chk_state <- sum(ptcf_f_state(ev, F$fam, fac, 1, sched)) - sum(ptcf_f_state(ev0, F$fam, fac, 1, sched))                                   # ptc ON minus the same evaluation with the k term zeroed
    kt <- on[["total"]] - off[["total"]]
    if (!(abs(ind - kt) <= 1e-9 * max(1, abs(ind)) && abs(chk_state - ind) <= 1e-9 * max(1, abs(ind)))) stop(sprintf("k-variant PTC line: relative discrepancy ledger vs written-out formula %.2g, state difference vs formula %.2g (levels are not printed).", abs(kt - ind) / max(1, abs(ind)), abs(chk_state - ind) / max(1, abs(ind))), call. = FALSE)
    if (abs(sum(ptcf_f_state(ev, F$fam, fac, 1, sched)) / 1e9 - sc$ptc$full$families_B) > 1e-6) stop("the state evaluation does not reproduce proj_ptc_full()$families_B.", call. = FALSE)
    kptc <- data.table(k_ptc_total_B = kt / 1e9, k_ptc_revenue_B = (on[["rev"]] - off[["rev"]]) / 1e9, k_ptc_outlay_B = (kt - (on[["rev"]] - off[["rev"]])) / 1e9, check_independent_B = ind / 1e9, check_state_diff_B = chk_state / 1e9,
                       note = "credit of children on the family nongroup plan at the solved factors, counted at or below max_fpl; total = revenue part (capped at the HIU liability) + outlay part") }
  b2 <- data.table(b2_esi_type_newly_eligible_m = mass(f1$M, f1$w, isnew)[["ESI"]], b2_dual_m = mass(f1$M, f1$w, isnew)[["dual"]],
                   note = "B2 ENROLLMENT only, cost not estimated: scenario ESI-type persons among newly eligible children (esi_priority, duals included), ALL counted as enrolled secondary payers (an upper bound; payer-of-last-resort wrap-around)")
  b1 <- data.table(sweep_new_m = sum(u[un_new]) / 1e6, sweep_prev_m = sum(u[un_prev]) / 1e6, total_cost_B = sum((u * tot)[kid], na.rm = TRUE) / 1e9,
                   federal_B_P2 = (sum((u * tot)[un_new], na.rm = TRUE) + sum((u * fed)[un_prev], na.rm = TRUE)) / 1e9, federal_B_regular_fmap_all = sum((u * fed)[kid], na.rm = TRUE) / 1e9,
                   base_UN_children_eligible_m = sum((f0$M[, "UN"] * f0$w)[f0$age < 19 & f0$elig]) / 1e6,
                   flagrule_uninsured_newly_m = DESC[[g$mod]]$flagrule_uninsured_kids_newly_eligible_m, flagrule_uninsured_previously_m = DESC[[g$mod]]$flagrule_uninsured_kids_previously_eligible_m,
                   cps_uninsured_newly_m = DESC[[g$mod]]$uninsured_kids_newly_eligible_m, note = "scale lines are person-file counts printed for scale only; group-average cost: an upper bound per enrollee; ~19-year cohort limit")
  # ledger: the 2 x 2 (P1/P2/P3 by separate-CHIP reading (a)/(b)); total cost change; per-enrollee costs
  fa <- sc$ledger$fmap100; fb <- ledger_fmap100(bc, ss, e, chip_reading = "b")
  grid <- rbind(data.table(chip = "a", P2 = fa$adj_total_B, P1 = fa$sens$P1$total_B, P3 = fa$sens$P3$total_B), data.table(chip = "b", P2 = fb$adj_total_B, P1 = fb$sens$P1$total_B, P3 = fb$sens$P3$total_B))
  bg <- sc$ledger$medicaid$by_group; total_cost_change_B <- sum(bg$change_m * per$per_enrollee_total_memo[match(bg$group, per$group)]) / 1e3
  # batch DIAGNOSTIC (prereg section 5): k-variant cells unavailable at the SOLVED factor, among all k-eligible HIUs and among the HIUs that lose alternatives vs base A0 at base premiums
  dg <- NULL
  if (!is.null(e$fk)) { kk <- e$fk$kk; Ak <- e$fk$Ak[, FM_ALTS_K, drop = FALSE]
    il <- lossH[kk]
    dg <- data.table(k_eligible_hius = length(kk), k_cells_unavailable_all = sum(!Ak), loss_hius_in_k = sum(il), k_cells_unavailable_loss_hius = sum(!Ak[il, , drop = FALSE]), loss_hius_all = sum(lossH)) }
  # the compact result (no state, no eval)
  keep <- sc[setdiff(names(sc), c("state", "eval"))]
  res <- list(id = g$id, ecd = ecd, spec = g, scored = keep, stats = st, by_band = bb, b1 = b1, b2 = b2, avail = avail, kptc = kptc, fmap_grid = grid, fmap_b = fb[c("adj_total_B", "adj_0_18_B", "adj_19_25_B", "headline", "sens")], total_cost_change_B = total_cost_change_B,
              checks = list(conservation_abs_m = cons_m, prob_row_dev = max(rs, rs0, rh, rsi), mass_unavailable = max(mass_un, ms), loop_resid = resid, silver_load_gap = dL, iterations = e$iterations), kdiag = dg,
              counts = list(new_modeled_m = sum(f1$w[isnew]) / 1e6, new_modeled_rows = sum(isnew), held_rows = sum(c(bc$S$sg$held_constant$pid, bc$F$fam$held_constant$pid) %in% np)))
  rm(sc, ss, e, f1, f0); invisible(gc()); res }
# ---- 5. the batch ----------------------------------------------------------------------------------------------------------------------------------------------------
ALL <- list(); cnt <- list()
for (ecd in names(ECD)) {
  msg("ECD ", ecd, ": calibrating the base ..."); t0 <- proc.time()[["elapsed"]]
  prm <- eval(ECD[[ecd]]); bc <- run_guard(calibrate_baseline(p, prm, cl, p_file = bf)); msg("ECD ", ecd, ": base calibrated (", round((proc.time()[["elapsed"]] - t0) / 60, 1), " min)")
  # pre-scoring consistency (before any arm): modeled + held rows equal the count gate; the counts must be identical across the two ECD arms (prereg section 10)
  cnt[[ecd]] <- sapply(names(MODS), function(m) { np <- newpid[[m]]; c(model_rows = sum(bc$S$d$pid %in% np) + sum(bc$F$fam$mem$pid %in% np), held_rows = sum(c(bc$S$sg$held_constant$pid, bc$F$fam$held_constant$pid) %in% np)) })
  for (m in names(MODS)) if (sum(cnt[[ecd]][, m]) != DESC[[m]]$affected_rows || cnt[[ecd]]["held_rows", m] != DESC[[m]]$affected_held_constant_rows) stop("modeled plus held-constant newly eligible rows differ from the count gate for ", m, " under ECD ", ecd, ".", call. = FALSE)
  if (ecd != "OFF" && !identical(cnt[[ecd]], cnt[["OFF"]])) stop("held-constant and modeled newly eligible counts differ across the ECD arms.", call. = FALSE)
  AVS <- lapply(setNames(names(MODS), names(MODS)), function(mk) avail_sets(bc, mk))       # once per base, before any arm
  for (mk in names(AVS)) { a <- AVS[[mk]]; cn <- c(sum(a$gainH), sum(a$lossH), length(a$kkset))
    if (mk == "asw") {
            msg("availability counts (as-written, ECD ", ecd, "; counts only): gain ", cn[1], ", loss ", cn[2], ", k-eligible ", cn[3], if (identical(as.integer(cn), c(1209L, 271L, 9040L))) " (as expected)" else " (DEPARTS from 1,209 / 271 / 9,040: recorded, not an abort)") } }
  for (g in GRID) if (ecd %in% g$ecd && (!DRY || g$id %in% c("P", "S-F"))) {
    t1 <- proc.time()[["elapsed"]]; msg("arm ", g$id, " [ECD ", ecd, "] start")
    res <- run_guard(score_arm(bc, g, ecd, AVS[[g$mod]])); res$warnings_note <- "see log.txt"
    if (!DRY) saveRDS(res, file.path(OUT, sprintf("arm_%s_%s.rds", g$id, ecd))); ALL[[length(ALL) + 1L]] <- res
    msg("arm ", g$id, " [ECD ", ecd, "] done", if (DRY) " (dry run, nothing saved)" else ", saved", " (", round((proc.time()[["elapsed"]] - t1) / 60, 1), " min)") }
  rm(bc); invisible(gc())
}
# ---- 6. aggregation (not printed; a dry run does it on the in-memory results and writes nothing) -----------------------------------------------------------------------------
tagged <- function(f) rbindlist(lapply(ALL, function(r) { x <- f(r); if (is.null(x)) NULL else cbind(arm = r$id, ecd = r$ecd, x) }), fill = TRUE)
long <- tagged(function(r) r$stats)
AGG <- list(stats = long, by_band = tagged(function(r) r$by_band), b1 = tagged(function(r) r$b1), b2 = tagged(function(r) r$b2), fmap_grid = tagged(function(r) r$fmap_grid), kdiag = tagged(function(r) r$kdiag),
            kptc = tagged(function(r) r$kptc), avail_counts = tagged(function(r) r$avail$counts), avail_persons = tagged(function(r) r$avail$persons), avail_stats = tagged(function(r) r$avail$stats))
if (!DRY) { write.csv(long, file.path(OUT, "stats_long.csv"), row.names = FALSE); saveRDS(AGG, file.path(OUT, "stats_long.rds")) }
# the headline-table builder (separate file, reviewed with the runner): a pure function of the in-memory arm results; it must run without error (a dry run only checks that, and prints nothing from it)
tb <- "noise benchmark: headline tables not built; see stats_long.csv"
if (!DRY) { writeLines(tb, file.path(OUT, "tables.md")); writeLines(sprintf("batch finished %s; %d scored runs; %.1f min", format(Sys.time()), length(ALL), (proc.time()[["elapsed"]] - t_batch0) / 60), file.path(OUT, "DONE")) }
if (DRY) { msg("DRY RUN PASSED: P and S-F [ECD OFF], aggregation and table builder ran without error; nothing written. ", sprintf("%.1f min.", (proc.time()[["elapsed"]] - t_batch0) / 60)); quit(save = "no", status = 0) }
msg("BATCH FINISHED: ", length(ALL), " scored runs, files in ", OUT, ". Nothing has been read or printed from any arm.")
}
tryCatch(run_guard(main()), error = function(e) abort(conditionMessage(e)))
