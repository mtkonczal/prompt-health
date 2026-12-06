# =============================================================================
# p3_blind_run.R   (NewPath Phase 3: the blind Medicaid-loss test). Protocol: choice_model/output/p3_preregistration.md (signed off).
# ONE run per process:
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p3_blind_run.R --run=<RUN> [--out=choice_model/output]
#   RUN in A, B (headlines), A_S1..A_S4, B_S1..B_S4 (bracket, section 5), A_diag35, A_reporters, B_screen (diagnostics, section 4).
#   Rscript choice_model/analysis/p3_blind_run.R --robustness=A|B [--out=...]   (no model: reads saved CSVs, prints the section 5 label)
# Run from the repository root (or worktree root). Memory: base_cal about 1.1 GB, peak about 5 GB; the caller pins threads.
#
# Order of work (protocol section 7, items 2 and 3): environment and git hashes, params assertion, COUNT GATE (before any model work),
# calibrate_baseline(), score_policy(include = c("state", "eval")), convergence check, conservation check, statistics, marketplace
# subsidy split with its gates, grade (headline runs A and B only), dated CSV and markdown. Any gate failure writes a VOID file and stops.
# NO number from a scenario is looked at by the code path except as the protocol defines it; nothing here is tuned.
# Design rule: this file never falls back (no "fixed" premium loop unless the run name says S3, no skipped gate).
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)

# ---- constants fixed by the protocol ------------------------------------------------------------------------------
P3_SHA256_PERSONS <- "ea0bc39f344e54d1671a3f2b6f5ab62bcc7aac202010240459125ab705de4e01"
P3_RUNS <- c("A", "B", paste0("A_S", 1:4), paste0("B_S", 1:4), "A_diag35", "A_reporters", "B_screen")
P3_SEED <- 20261128L
P3_BANDS <- c("0-50", "50-100", "100-138", "138-200", "200+")
P3_TOL_CONS <- 1e-6       # conservation and split gates, millions of persons
P3_BLOB_PROTOCOL <- "f397e3770e63154ca9643d95b7104138ccff895b"   # git hash-object of p3_preregistration.md at sign-off
P3_BLOB_SWITCHES <- "29b956b2d7b70233d6c7b4a0095a67de8ac029a4"   # git hash-object of R/17_switches.R at 9784329
P3_TOL_DENIED <- 1e-9     # Switch B test 1, millions of persons

# Count gate (protocol section 1). Names are fields of p3_switch_describe(); names ending in _m are compared with tolerance 0.01
# (millions), the others exactly (rows, jurisdictions).
P3_GATE_A      <- list(n_states = 41L, expansion_rows = 7353L, expansion_persons_m = 19.24, held_constant_dual_adults_rows = 536L, held_constant_dual_adults_m = 1.33)
P3_GATE_A35    <- list(n_states = 16L, expansion_rows = 2465L, expansion_persons_m = 6.31)
P3_GATE_B      <- list(n_states = 42L, applicable_rows = 7429L, applicable_persons_m = 19.55, noncomplier_rows = 1770L, noncomplier_persons_m = 5.02,
                       procedural_rows = 1938L, procedural_persons_m = 5.02, held_constant_dual_adults_rows = 236L, held_constant_dual_adults_m = 0.61)
P3_GATE_B_SCREEN <- list(n_states = 42L, applicable_rows = 7429L, applicable_persons_m = 19.55, noncomplier_rows = 1770L, noncomplier_persons_m = 5.02, procedural_rows = 0L)
# A_reporters: the expansion set is the headline's, reporters-only rows are ADDED (protocol gives no count for them, logged only);
# affected totals and held duals change with them, so only the headline's expansion counts are gated.
P3_GATE_A_REP  <- list(n_states = 41L, expansion_rows = 7353L, expansion_persons_m = 19.24)

# Run specification: which switch, which score_policy changes, which parameter set (protocol sections 1 and 5).
p3_run_spec <- function(run) {
  if (!run %in% P3_RUNS) stop("--run must be one of: ", paste(P3_RUNS, collapse = ", "), call. = FALSE)
  sw <- if (grepl("^A", run)) "A" else "B"
  spec <- list(run = run, switch = sw, shifter_rule = "base_cell", premium_loop = "solve", params = "s14", headline = run %in% c("A", "B"),
               modifier = if (sw == "A") quote(p3_switch_a()) else quote(p3_switch_b(procedural_ratio = 1)),
               gate = if (sw == "A") P3_GATE_A else P3_GATE_B,
               gate_note = "all gate items apply")
  if (grepl("_S1$", run)) spec$shifter_rule <- "donor_cell"
  if (grepl("_S2$", run)) spec$shifter_rule <- "neutral"
  if (grepl("_S3$", run)) spec$premium_loop <- "fixed"
  if (grepl("_S4$", run)) spec$params <- "configA"
  if (run == "A_diag35") { spec$modifier <- quote(p3_switch_a(target_adult_share = 0.35)); spec$gate <- P3_GATE_A35
    spec$gate_note <- "Switch A at target_adult_share 0.35: gated on 16 states, 2,465 rows, 6.31M; the headline held-dual counts do not apply (a subset of states)" }
  if (run == "A_reporters") { spec$modifier <- quote(p3_switch_a(include_reporters_only = TRUE)); spec$gate <- P3_GATE_A_REP
    spec$gate_note <- "reporters-only included: gated on the headline expansion counts only; reporters-only rows are logged; affected totals and held duals are not gated (they include the added rows)" }
  if (run == "B_screen") { spec$modifier <- quote(p3_switch_b(procedural_ratio = 0)); spec$gate <- P3_GATE_B_SCREEN
    spec$gate_note <- "screen only (procedural_ratio 0): procedural rows must be 0; the primary run's procedural and held-dual counts do not apply" }
  spec
}

# Parameter assertions (protocol section 5 and section 1). Returns the prm; stops if any resolved value differs.
p3_params <- function(which) {
  if (which == "s14") { prm <- cm_params(preset = "s14"); want <- list(prem_scale = 1, spend_scale = 1 / 1.1253, fam_segment = FALSE, un_debt_theta = 0.030, beta = 1.05e-3) }
  else { prm <- cm_params_from_config("choice_model/config/configA.R"); want <- list(prem_scale = 0.89, spend_scale = 0.7909, fam_segment = TRUE, un_debt_theta = 0.0528, beta = 1.085e-3) }
  got <- lapply(names(want), function(nm) prm[[nm]]); names(got) <- names(want)
  cat(sprintf("resolved params (%s): %s\n", which, paste(sprintf("%s=%s", names(got), vapply(got, function(v) format(v, digits = 10), "")), collapse = ", ")))
  for (nm in names(want)) {
    same <- if (is.logical(want[[nm]])) identical(isTRUE(got[[nm]]), want[[nm]]) else isTRUE(all.equal(got[[nm]], want[[nm]], tolerance = 1e-9))
    if (!same) stop(sprintf("PARAM MISMATCH (%s): %s resolved to %s, protocol requires %s", which, nm, format(got[[nm]], digits = 10), format(want[[nm]], digits = 10)), call. = FALSE)
  }
  # Fixed features of both parameter sets (protocol section 1): 2019 form, silver loading, real plans, M4 and O4 on.
  if (!identical(prm$utility_form, "2019") || !isTRUE(prm$silver_load) || !isTRUE(prm$real_plans) || !isTRUE(prm$off_dominance) || !isTRUE(prm$mcd_credit_bar))
    stop("PARAM MISMATCH: expected utility_form 2019, silver_load, real_plans, off_dominance (O4) and mcd_credit_bar (M4) TRUE.", call. = FALSE)
  prm
}

# ---- gate helpers -----------------------------------------------------------------------------------------------------
p3_check_counts <- function(d, gate) {
  rows <- lapply(names(gate), function(nm) {
    got <- d[[nm]]; want <- gate[[nm]]
    ok <- !is.null(got) && length(got) == 1 && if (grepl("_m$", nm)) abs(got - want) <= 0.01 else identical(as.integer(got), as.integer(want))
    data.frame(item = nm, expected = want, got = if (is.null(got)) NA_real_ else as.numeric(got), ok = isTRUE(ok))
  })
  do.call(rbind, rows)
}

p3_sha256 <- function(path) {
  out <- suppressWarnings(tryCatch(system2("shasum", c("-a", "256", shQuote(path)), stdout = TRUE, stderr = FALSE), error = function(e) character(0)))
  if (length(out) == 1 && grepl("^[0-9a-f]{64}", out)) return(substr(out, 1, 64))
  if (requireNamespace("openssl", quietly = TRUE)) return(as.character(openssl::sha256(file(path))))
  stop("Cannot compute SHA-256: neither shasum nor the openssl package is available.", call. = FALSE)
}

p3_git <- function(...) { r <- suppressWarnings(tryCatch(system2("git", c(...), stdout = TRUE, stderr = FALSE), error = function(e) NA_character_)); if (!length(r)) NA_character_ else r[1] }

# ---- statistics (protocol section 2) ----------------------------------------------------------------------------------------
# cov: $coverage of score_policy() (columns scope, fpl_def, unit_set, convention, band, group, base, scen, change; millions of persons).
# Sum of the change in `groups` over the bands `plus` minus the bands `minus`, scope "total", annual MAGI FPL.
p3_chg <- function(cov, unit_set, convention, groups, plus, minus = character(0)) {
  # The mask is built OUTSIDE data.table's [ ]: inside it, the bare names unit_set and convention would resolve to the table's own columns
  # (always TRUE) instead of the function arguments, silently summing every unit set and convention.
  keep <- cov$scope == "total" & cov$fpl_def == "fpl" & cov$unit_set == unit_set & cov$convention == convention
  x <- cov[which(keep)]
  one <-function(g, bands) sum(x$change[x$group == g & x$band %in% bands])
  stats::setNames(vapply(groups, function(g) one(g, plus) - one(g, minus), numeric(1)), groups)
}

# Band specs. "pooled_50_200" = ratio of SUMMED band changes (not a mean of ratios); "ALL_minus_50_100" = ALL minus the 50-100 band for numerator
# and denominator (protocol section 2, derived rows).
p3_band_specs <- function() c(stats::setNames(lapply(c("ALL", P3_BANDS), function(b) list(plus = b, minus = character(0))), c("ALL", P3_BANDS)),
                              list(pooled_50_200 = list(plus = c("50-100", "100-138", "138-200"), minus = character(0)),
                                   ALL_minus_50_100 = list(plus = "ALL", minus = "50-100")))

# Long table of all statistics: L, group changes, shares. Both conventions, all three unit sets, all band specs.
p3_stats_table <- function(cov, held_dual_m, run) {
  out <- list(); specs <- p3_band_specs()
  for (us in c("all", "changed_only", "unchanged_spillover")) for (cv in c("esi_priority", "any_source")) {
    grp <- c("UN", "MCD", "ESI", "MKT", "OFF", if (cv == "any_source") "DUAL_ESI_MCD")
    for (bn in names(specs)) {
      ch <- p3_chg(cov, us, cv, grp, specs[[bn]]$plus, specs[[bn]]$minus)
      L <- -ch[["MCD"]]
      v <- c(dMCD = ch[["MCD"]], L = L, dUN = ch[["UN"]], dMKT = ch[["MKT"]], dESI = ch[["ESI"]], dOFF = ch[["OFF"]],
             if (cv == "any_source") c(dDUAL_ESI_MCD = ch[["DUAL_ESI_MCD"]]),
             s_UN = ch[["UN"]] / L, s_MKT = ch[["MKT"]] / L, s_ESI = ch[["ESI"]] / L, s_OFF = ch[["OFF"]] / L)
      if (!is.finite(L) || L <= 0) v[grepl("^s_", names(v))] <- NA_real_
      out[[length(out) + 1]] <- data.table::data.table(run = run, stat = names(v), unit_set = us, convention = cv, band = bn, value = as.numeric(v), label = NA_character_)
    }
  }
  r <- data.table::rbindlist(out)
  # Stated bound (ungraded): any-source uninsured share with the held-constant duals added to the loss (protocol section 2, bullet 5).
  ch <- p3_chg(cov, "all", "any_source", c("UN", "MCD"), "ALL")
  r <- rbind(r, data.table::data.table(run = run, stat = "s_UN_any", unit_set = "all", convention = "any_source", band = "ALL",
                                       value = ch[["UN"]] / (-ch[["MCD"]] + held_dual_m), label = NA_character_))
  r[]
}

# Conservation (protocol section 2): dUN + dMKT + dESI + dOFF + dMCD = 0 (esi_priority); any_source subtracts the dual memo group.
# Checked on band ALL for every unit set and both conventions. Returns the largest absolute residual by cell.
p3_conservation <- function(cov) {
  r <- list()
  for (us in c("all", "changed_only", "unchanged_spillover")) for (cv in c("esi_priority", "any_source")) {
    ch <- p3_chg(cov, us, cv, c("UN", "MCD", "ESI", "MKT", "OFF", if (cv == "any_source") "DUAL_ESI_MCD"), "ALL")
    res <- sum(ch[c("UN", "MCD", "ESI", "MKT", "OFF")]) - (if (cv == "any_source") ch[["DUAL_ESI_MCD"]] else 0)
    r[[length(r) + 1]] <- data.frame(unit_set = us, convention = cv, residual = res)
  }
  do.call(rbind, r)
}

# ---- grading (protocol section 3; applied to the headline runs A and B only) -------------------------------------------------------
grade_A <- function(s_UN) {
  if (length(s_UN) != 1 || !is.finite(s_UN)) stop("grade_A: s_UN must be one finite number.", call. = FALSE)
  if (s_UN >= 0.38 && s_UN <= 0.56) "PASS"
  else if ((s_UN >= 0.32 && s_UN < 0.38) || (s_UN > 0.56 && s_UN <= 0.62)) "PARTIAL"
  else "FAIL"
}
# Three binary tests, all needed for PASS. Inputs in millions of persons. dMKT_unsub_denied is reported beside test 2, never graded.
grade_B <- function(sub_denied_scen_m, dMKT_unsub_m, L_m, s_UN, dMKT_unsub_denied_m = NA_real_) {
  if (!all(is.finite(c(sub_denied_scen_m, dMKT_unsub_m, L_m, s_UN))) || L_m <= 0) stop("grade_B: all inputs must be finite and L > 0.", call. = FALSE)
  t1 <- abs(sub_denied_scen_m) <= P3_TOL_DENIED
  r2 <- dMKT_unsub_m / L_m; t2 <- r2 <= 0.03
  t3 <- s_UN >= 0.80
  list(test1_denied_subsidized_zero = t1, test2_unsub_mkt_share_le_0.03 = t2, test3_s_UN_ge_0.80 = t3, grade = if (t1 && t2 && t3) "PASS" else "FAIL",
       margins = c(test1 = P3_TOL_DENIED - abs(sub_denied_scen_m), test2 = 0.03 - r2, test3 = s_UN - 0.80),
       dMKT_unsub_over_L = r2, dMKT_unsub_denied_over_L = dMKT_unsub_denied_m / L_m)
}

# Robustness label (protocol section 5 reading rule). Pure function of grades; the CSV wrapper below recomputes grades from saved statistics.
# kind "A": headline PASS = ROBUST if S1-S4 all PASS, FRAGILE if any FAIL, else "robust to partial"; PARTIAL = FRAGILE if any FAIL, else "PARTIAL"; FAIL = FAIL.
# kind "B": binary; PASS = ROBUST if all four pass, else FRAGILE; FAIL = FAIL.
p3_robustness <- function(kind, headline, bracket) {
  if (length(bracket) != 4) stop("p3_robustness: the bracket is S1-S4 (four grades).", call. = FALSE)
  if (kind == "A") {
    if (headline == "FAIL") return("FAIL")
    if (headline == "PASS") return(if (all(bracket == "PASS")) "PASS (ROBUST)" else if (any(bracket == "FAIL")) "PASS (FRAGILE)" else "PASS (robust to partial)")
    if (headline == "PARTIAL") return(if (any(bracket == "FAIL")) "PARTIAL (FRAGILE)" else "PARTIAL")
    stop("p3_robustness: unknown headline grade.", call. = FALSE)
  }
  if (headline == "FAIL") return("FAIL")
  if (headline == "PASS") return(if (all(bracket == "PASS")) "PASS (ROBUST)" else "PASS (FRAGILE)")
  stop("p3_robustness: unknown headline grade for kind B.", call. = FALSE)
}
p3_stat <- function(dt, stat, unit_set = "all", convention = "esi_priority", band = "ALL") {
  v <- dt$value[dt$stat == stat & dt$unit_set == unit_set & dt$convention == convention & dt$band == band]
  if (length(v) != 1) stop(sprintf("saved CSV lacks exactly one row for %s (%s, %s, %s).", stat, unit_set, convention, band), call. = FALSE)
  v
}
p3_grade_from_csv <- function(path, kind) {
  dt <- data.table::fread(path)
  if (kind == "A") return(grade_A(p3_stat(dt, "s_UN")))
  grade_B(p3_stat(dt, "mkt_scen_sub_denied_m"), p3_stat(dt, "dMKT_unsub"), p3_stat(dt, "L"), p3_stat(dt, "s_UN"), p3_stat(dt, "dMKT_unsub_denied"))$grade
}
p3_latest_csv <- function(run, out_dir) {
  f <- sort(list.files(out_dir, pattern = sprintf("^p3_blind_%s_[0-9]{8}_[0-9]{6}[.]csv$", run), full.names = TRUE))
  if (!length(f)) stop("no saved CSV for run ", run, " in ", out_dir, call. = FALSE)
  if (length(f) > 1) stop("more than one saved CSV for run ", run, " (", paste(basename(f), collapse = ", "), "): move the superseded ones away; the runner never picks silently.", call. = FALSE)
  f
}
p3_robustness_from_csvs <- function(kind, out_dir) {
  runs <- c(kind, paste0(kind, "_S", 1:4)); paths <- vapply(runs, p3_latest_csv, "", out_dir = out_dir)
  cat("CSVs used:\n", paste0("  ", runs, ": ", paths, "\n"), sep = "")
  g <- vapply(paths, p3_grade_from_csv, "", kind = kind); names(g) <- runs
  list(grades = g, paths = paths, label = p3_robustness(kind, g[[1]], unname(g[-1])))
}

# ---- person-level marketplace split by subsidy status (protocol section 2, bullet "Marketplace split by subsidy status") ---------------
# Returns long table: pop ("all", "denied"), status ("sub", "unsub"), comp ("single_own", "family_own", "family_SM"), millions of persons.
# ASSUMPTIONS (each checked by the gates in the caller and by the synthetic self-test):
#  1. SINGLES. e$sP[, c(mB, mS, mG)] is each single's probability of the three marketplace alternatives; the person weight is S$d$wgt. A single
#     is SUBSIDIZED iff e$sp$ptc > 0 (cm_premiums(): ptc_amount() is 0 unless ptc_base_elig, which excludes ptc_barred and the M4 bar).
#  2. FAMILY MEMBERS, own marketplace alternatives mB/mS/mG. Row h of e$fP is HIU h (hiu$h == seq_len(nrow(hiu)), asserted; mem$h is the HIU
#     row). A member is a marketplace enrollee under alternative a iff fm_member_type(a, fm_member_cover(mem, a)) == "MKT" (cover "F": lawfully
#     present and not public-eligible). This is exactly the rule behind F$tc$W$MKT, which p2_family_groups() sums, so the person total
#     reproduces the coverage table's family MKT. Person mass = fP[h, a] * mem$wgt (NOT hiu$W / n_mod, which is the dollar weight).
#     SUBSIDIZED iff mem$ptc_elig_m (on plan, not ptc_barred, passes the affordability/firewall rule) AND e$fp$ptc[h] > 0 (the HIU's credit).
#     In a mixed HIU (one barred adult, one eligible spouse) only the spouse is subsidized: the barred adult is unsubsidized, as protocol says.
#  3. FAMILY MEMBERS, SM1/SM2 alternatives (offer holder k on self-only ESI, rest of the family in the marketplace). Marketplace members are
#     those whose fm_member_type is "MKT" (the non-takers who are lawful and not public). SUBSIDIZED iff mem$ptc_elig_m AND ptc_k[h] > 0, with
#     ptc_k recomputed exactly as in 14_ptc_full.R:33-37 (fm_premiums() does not return it). fac is the premium factor of the evaluation.
#  4. Credit cap by gross premium (pmin(ptc, gross)) is ignored: ptc > 0 is the status test, as the protocol says; a credit that exceeds the
#     premium still makes the person subsidized.
#  5. DENIED = pid in denied_pid (the SCENARIO's ptc_barred persons, for the baseline evaluation too, so base and scenario count the same people).
p3_mkt_split <- function(S, F, e, fac, sched, denied_pid) {
  rows <- list()
  add <- function(comp, w, sub, pid) {
    den <- pid %in% denied_pid
    for (pop in c("all", "denied")) { m <- if (pop == "all") rep(TRUE, length(w)) else den
      for (st in c("sub", "unsub")) { sel <- m & (if (st == "sub") sub else !sub)
        rows[[length(rows) + 1]] <<- data.table::data.table(pop = pop, status = st, comp = comp, millions = sum(w[sel])) } }
  }
  d <- S$d
  for (g in c("mB", "mS", "mG")) add("single_own", e$sP[, g] * d$wgt / 1e6, (e$sp$ptc > 0) %in% TRUE, d$pid)
  hu <- F$fam$hiu; mem <- F$fam$mem
  if (!identical(as.integer(hu$h), seq_len(nrow(hu))) || nrow(e$fP) != nrow(hu) || !all(fm_alts %in% colnames(e$fP))) stop("p3_mkt_split: HIU row / probability alignment fails.", call. = FALSE)
  if (!all(c("ptc_elig_m", "ptc_barred") %in% names(mem))) stop("p3_mkt_split: member table lacks ptc_elig_m or ptc_barred.", call. = FALSE)
  fv <- tier_factor(fac)
  mk_w <- function(a) { ty <- fm_member_type(a, fm_member_cover(mem, a)); e$fP[mem$h, a] * mem$wgt * (ty == "MKT") / 1e6 }
  for (a in c("mB", "mS", "mG")) add("family_own", mk_w(a), (mem$ptc_elig_m & e$fp$ptc[mem$h] > 0) %in% TRUE, mem$pid)
  for (k in 1:2) {
    el_k <- hu[[paste0("elig_x", k)]] & hu$fpl_proj <= sched$max_fpl
    ptc_k <- ptc_amount(el_k, hu$fpl_proj, hu$magi_proj, hu$base21 * fv[["S"]] * hu[[paste0("rate_elig_x", k)]], 1, sched)
    for (t in c("B", "S", "G")) add("family_SM", mk_w(paste0("SM", k, t)), (mem$ptc_elig_m & ptc_k[mem$h] > 0) %in% TRUE, mem$pid)
  }
  data.table::rbindlist(rows)[, .(millions = sum(millions)), by = .(pop, status, comp)][]
}
p3_split_total <- function(sp, pop, status = NULL) sum(sp$millions[sp$pop == pop & (is.null(status) | sp$status %in% status)])

# Person-level probability of coverage type `type` (e.g. "MCD") for each family member row, at fP (reporting and the base-rate log only).
p3_member_prob <- function(F, fP, type) {
  mem <- F$fam$mem; acc <- numeric(nrow(mem))
  for (a in fm_alts) { ty <- fm_member_type(a, fm_member_cover(mem, a)); acc <- acc + fP[mem$h, a] * (ty == type) }
  acc
}

# ---- output writers ---------------------------------------------------------------------------------------------------------
p3_stamp <- function() format(Sys.time(), "%Y%m%d_%H%M%S")
p3_out_path <- function(out_dir, run, stamp, ext, tag = NULL) {
  f <- file.path(out_dir, sprintf("p3_blind_%s%s_%s.%s", run, if (is.null(tag)) "" else paste0("_", tag), stamp, ext))
  if (file.exists(f)) stop("Refusing to overwrite ", f, call. = FALSE)
  f
}

# =============================================================================
# MAIN
# =============================================================================
p3_main <- function(args) {
  get_arg <- function(nm, default = NULL) { h <- grep(sprintf("^--%s=", nm), args, value = TRUE); if (length(h)) sub(sprintf("^--%s=", nm), "", h[1]) else default }
  out_dir <- get_arg("out", "choice_model/output")
  if (!is.null(get_arg("robustness"))) {
    kind <- get_arg("robustness"); if (!kind %in% c("A", "B")) stop("--robustness must be A or B.", call. = FALSE)
    r <- p3_robustness_from_csvs(kind, out_dir); print(r$grades); cat("Robustness label (protocol section 5):", r$label, "\n"); return(invisible(r))
  }
  run <- get_arg("run"); if (is.null(run)) stop("usage: Rscript choice_model/analysis/p3_blind_run.R --run=<", paste(P3_RUNS, collapse = "|"), "> [--out=dir]", call. = FALSE)
  spec <- p3_run_spec(run)
  LOG <- character(0); say <- function(...) { s <- sprintf(...); cat(s, "\n", sep = ""); LOG <<- c(LOG, s) }
  stamp <- p3_stamp(); dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
  void <- function(reason) {
    f <- p3_out_path(out_dir, run, stamp, "md", tag = "VOID")
    writeLines(c(sprintf("# VOID run %s (%s)", run, stamp), "", "**This run is void and is not graded.**", "", paste("Reason:", reason), "", "## Log before the failure", "", "```", LOG, "```"), f)
    stop("RUN VOID: ", reason, " (see ", f, ")", call. = FALSE)
  }
  tm <- list(); t_start <- proc.time()[["elapsed"]]

  # ---- environment ------------------------------------------------------------------------------------------------------
  if (!identical(Sys.getenv("OMP_NUM_THREADS"), "1") || !identical(Sys.getenv("VECLIB_MAXIMUM_THREADS"), "1")) stop("Set OMP_NUM_THREADS=1 and VECLIB_MAXIMUM_THREADS=1 before running; one R process at a time.", call. = FALSE)
  if (!file.exists("choice_model/R/17_switches.R")) stop("Run from the repository root (choice_model/R/17_switches.R not found).", call. = FALSE)
  for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
  say("# p3 blind run %s, started %s, pid %d", run, format(Sys.time(), "%Y-%m-%d %H:%M:%S"), Sys.getpid())
  say("R: %s; RNGkind: %s; OMP_NUM_THREADS=%s VECLIB_MAXIMUM_THREADS=%s", R.version.string, paste(RNGkind(), collapse = "/"), Sys.getenv("OMP_NUM_THREADS"), Sys.getenv("VECLIB_MAXIMUM_THREADS"))
  pf <- "choice_model/output/p3_preregistration.md"; sf <- "choice_model/R/17_switches.R"
  say("git HEAD %s; branch %s; working tree dirty files: %s", p3_git("rev-parse", "HEAD"), p3_git("rev-parse", "--abbrev-ref", "HEAD"), length(suppressWarnings(system2("git", c("status", "--porcelain"), stdout = TRUE))))
  say("protocol file: blob %s, last commit %s", p3_git("hash-object", pf), p3_git("log", "-1", "--format=%H", "--", pf))
  say("17_switches.R: blob %s, last commit %s", p3_git("hash-object", sf), p3_git("log", "-1", "--format=%H", "--", sf))
  # Provenance pins (protocol section 7 item 1): abort before any calibration unless the signed-off files are exactly as recorded and model code is clean.
  if (!identical(p3_git("hash-object", pf), P3_BLOB_PROTOCOL)) stop(sprintf("PROVENANCE: %s blob %s != pinned %s", pf, p3_git("hash-object", pf), P3_BLOB_PROTOCOL), call. = FALSE)
  if (!identical(p3_git("hash-object", sf), P3_BLOB_SWITCHES)) stop(sprintf("PROVENANCE: %s blob %s != pinned %s", sf, p3_git("hash-object", sf), P3_BLOB_SWITCHES), call. = FALSE)
  dirty <- suppressWarnings(system2("git", c("status", "--porcelain", "--", "choice_model/R"), stdout = TRUE))
  if (length(dirty)) stop("PROVENANCE: uncommitted changes under choice_model/R: ", paste(dirty, collapse = "; "), call. = FALSE)
  say("provenance pins: protocol and 17_switches.R blobs match; choice_model/R clean")
  say("spec: run %s, switch %s, params %s, shifter_rule %s, premium_loop %s, headline %s", run, spec$switch, spec$params, spec$shifter_rule, spec$premium_loop, spec$headline)
  prm <- p3_params(spec$params)

  # ---- COUNT GATE (before any model work) --------------------------------------------------------------------------------
  root <- normalizePath("."); bf <- cm_base_file(root)
  if (!file.exists(bf)) stop("person file not found: ", bf, call. = FALSE)
  sha <- p3_sha256(bf); say("SHA-256 %s = %s", basename(bf), sha)
  if (!identical(sha, P3_SHA256_PERSONS)) void(sprintf("person file SHA-256 %s differs from the protocol's %s", sha, P3_SHA256_PERSONS))
  p <- readRDS(bf)
  modifier <- eval(spec$modifier)
  d <- p3_switch_describe(modifier, p)
  chk <- p3_check_counts(d, spec$gate)
  say("COUNT GATE (%s): %s", run, spec$gate_note)
  for (i in seq_len(nrow(chk))) say("  %-34s expected %10.2f  got %10.2f  %s", chk$item[i], chk$expected[i], chk$got[i], if (chk$ok[i]) "ok" else "MISMATCH")
  oth <- setdiff(names(d)[vapply(d, function(v) is.numeric(v) && length(v) == 1, NA)], names(spec$gate))
  say("  other describe() fields (logged, not gated): %s", paste(sprintf("%s=%s", oth, vapply(d[oth], format, "", digits = 6)), collapse = ", "))
  if (!all(chk$ok)) void("count gate failed: " %+% paste(chk$item[!chk$ok], collapse = ", "))
  held_dual_m <- if (!is.null(d$held_constant_dual_adults_m)) d$held_constant_dual_adults_m else NA_real_
  # Switch B primary: the denied pids split into non-compliers (screen only) and the procedural draw, for the base-rate log below.
  b_sets <- NULL
  if (spec$switch == "B" && run != "B_screen") {
    den_of <- function(m) { po <- m(data.table::copy(p)); po$pid[po$ptc_barred %in% TRUE] }
    d0 <- den_of(p3_switch_b(procedural_ratio = 0)); d1 <- den_of(p3_switch_b(procedural_ratio = 1))
    b_sets <- list(noncomplier = d0, procedural = setdiff(d1, d0))
  }
  rm(p); invisible(gc())

  # ---- base calibration -----------------------------------------------------------------------------------------------------
  cl <- applicable_pct_schedules()$current_law_2026
  say("calibrating the base (%s)...", spec$params)
  t0 <- proc.time()[["elapsed"]]; bc <- calibrate_baseline(readRDS(bf), prm, cl, p_file = bf); tm$calibrate_s <- proc.time()[["elapsed"]] - t0
  say("calibrate_baseline: %.1f s (%s)", tm$calibrate_s, paste(sprintf("%s %.1fs", names(bc$timing_s), unlist(bc$timing_s)), collapse = ", "))

  # ---- score_policy -----------------------------------------------------------------------------------------------------
  sspec <- list(label = run, sched_scen = cl, elig_modifier = modifier, shifter_rule = spec$shifter_rule, alpha_rule = "base",
                offers = list(mode = "none"), premium_loop = spec$premium_loop)
  warns <- character(0)
  t0 <- proc.time()[["elapsed"]]
  out <- tryCatch(withCallingHandlers(score_policy(bc, sspec, include = c("state", "eval")),
                                      warning = function(w) { warns <<- c(warns, conditionMessage(w)); invokeRestart("muffleWarning") }),
                  error = function(e) void("score_policy failed: " %+% conditionMessage(e)))
  tm$score_policy_s <- proc.time()[["elapsed"]] - t0
  say("score_policy: %.1f s; warnings: %s", tm$score_policy_s, if (length(warns)) paste(unique(warns), collapse = " | ") else "none")
  if (any(grepl("converge", warns, ignore.case = TRUE))) void("a convergence warning was raised: " %+% paste(unique(warns), collapse = " | "))
  e <- out$eval; ss <- out$state

  # ---- premium-loop convergence (never a silent fallback) --------------------------------------------------------------------
  conv_note <- "premium loop fixed at base factors (S3 sensitivity, no loop to check)"
  if (spec$premium_loop == "solve") {
    it <- out$premiums$iterations
    # uniroot() default maxiter is 1000; r$iter reaches it only on non-convergence. Residual check recomputes the loop's own equation at the
    # reported root: silver_components() on the final evaluation against the base anchor b0 (10_premium_loop.R solve_premiums_silver).
    cp <- silver_components(ss$S, ss$F, e)
    r_outer <- cp$Rstd / bc$b0$Rstd - e$phi_std; r_inner <- cp$L - e$csr_load
    say("premium loop: iterations %s, phi_std %.6f, silver phi %.6f, csr_load %.6f; residual outer %.2e, inner (load) %.2e", format(it), e$phi_std, e$phi, e$csr_load, r_outer, r_inner)
    if (is.null(it) || !is.finite(it) || it >= 1000) void(sprintf("premium loop iterations = %s (uniroot cap 1000)", format(it)))
    if (!is.finite(e$phi_std) || abs(r_outer) > 1e-4 || abs(r_inner) > 1e-6) void(sprintf("premium loop residuals too large: outer %.3e (limit 1e-4), inner %.3e (limit 1e-6)", r_outer, r_inner))
    conv_note <- sprintf("converged: iterations %s, residual outer %.2e, inner %.2e", format(it), r_outer, r_inner)
  }

  # ---- GATES FIRST (no outcome number is printed or logged until every gate has passed, so a VOID file never exposes outcomes) ----------
  # Conservation residuals are gate results, not outcomes: they are logged. Statistics and both splits are computed silently here.
  cov <- out$coverage
  cons <- p3_conservation(cov)
  say("CONSERVATION (sum of group changes, gate: |residual| < %.0e million):", P3_TOL_CONS)
  for (i in seq_len(nrow(cons))) say("  %-20s %-13s residual %+.3e", cons$unit_set[i], cons$convention[i], cons$residual[i])
  if (any(abs(cons$residual) >= P3_TOL_CONS)) void("conservation check failed: max |residual| " %+% format(max(abs(cons$residual))))
  st <- p3_stats_table(cov, held_dual_m, run)
  g <- function(stat, unit_set = "all", convention = "esi_priority", band = "ALL") p3_stat(st, stat, unit_set, convention, band)
  L <- g("L")
  if (!is.finite(L) || L <= 0) void("L is not positive (or not finite): the shares are undefined")
  say("GATE L > 0: ok")
  denied_pid <- c(ss$S$d$pid[ss$S$d$ptc_barred %in% TRUE], ss$F$fam$mem$pid[ss$F$fam$mem$ptc_barred %in% TRUE])
  say("denied (ptc_barred) modeled persons in the scenario state: %d rows", length(denied_pid))
  sp_s <- p3_mkt_split(ss$S, ss$F, e, out$premiums$factors_scen, cl, denied_pid)
  sp_b <- p3_mkt_split(bc$S, bc$F, bc$base_eval, bc$factors_base, cl, denied_pid)
  mk <- function(sp, pop, status = NULL) p3_split_total(sp, pop, status)
  dMKT_sub <- mk(sp_s, "all", "sub") - mk(sp_b, "all", "sub"); dMKT_unsub <- mk(sp_s, "all", "unsub") - mk(sp_b, "all", "unsub")
  dMKT_sub_den <- mk(sp_s, "denied", "sub") - mk(sp_b, "denied", "sub"); dMKT_unsub_den <- mk(sp_s, "denied", "unsub") - mk(sp_b, "denied", "unsub")
  dMKT_cov <- g("dMKT")
  # Split gates: the split must reproduce the coverage table's marketplace, in levels and in change (failure when |difference| >= tolerance).
  cov_lv <- function(col) { x <- cov[cov$scope == "total" & cov$fpl_def == "fpl" & cov$unit_set == "all" & cov$convention == "esi_priority" & cov$band == "ALL" & cov$group == "MKT", ]; x[[col]] }
  if (abs(mk(sp_s, "all") - cov_lv("scen")) >= P3_TOL_CONS || abs(mk(sp_b, "all") - cov_lv("base")) >= P3_TOL_CONS)
    void("split levels differ from the coverage table by at least " %+% format(P3_TOL_CONS) %+% " million (scenario or base)")
  if (abs(dMKT_sub + dMKT_unsub - dMKT_cov) >= P3_TOL_CONS) void("dMKT_sub + dMKT_unsub differs from the coverage dMKT by at least " %+% format(P3_TOL_CONS) %+% " million")
  say("GATE split: levels and change reproduce the coverage table (|difference| < %.0e): ok", P3_TOL_CONS)
  # Switch B test 1 is a pre-registered graded test (grade_B returns FAIL), not a void; flagged prominently.
  bar_flag <- spec$switch == "B" && abs(mk(sp_s, "denied", "sub")) > P3_TOL_DENIED
  if (bar_flag) say("*** BAR NOT EFFECTIVE: CODE ERROR SUSPECTED: denied persons' scenario subsidized marketplace = %.3e million (> 1e-9) ***", mk(sp_s, "denied", "sub"))
  say("ALL GATES PASSED; outcomes follow.")

  # ---- outcomes (printed only now) ---------------------------------------------------------------------------------------------
  say("HEADLINE STATISTICS (esi_priority, unit_set all, total, band ALL, annual MAGI FPL), millions of persons:")
  say("  L (Medicaid loss) %.4f | dUN %+.4f | dMKT %+.4f | dESI %+.4f | dOFF %+.4f", L, g("dUN"), g("dMKT"), g("dESI"), g("dOFF"))
  say("  s_UN %.4f | s_MKT %.4f | s_ESI %.4f | s_OFF %.4f", g("s_UN"), g("s_MKT"), g("s_ESI"), g("s_OFF"))
  say("  held-constant dual adults (ungraded bound): %s M; s_UN_any = %.4f", format(held_dual_m), g("s_UN_any", convention = "any_source"))
  for (us in c("changed_only", "unchanged_spillover")) say("  unit_set %-20s L %.4f | dUN %+.4f | dMKT %+.4f | dESI %+.4f | dOFF %+.4f | s_UN %.4f", us, g("L", us), g("dUN", us), g("dMKT", us), g("dESI", us), g("dOFF", us), g("s_UN", us))
  say("  by band (s_UN, s_MKT, s_ESI; L):")
  for (bn in names(p3_band_specs())) say("    %-18s s_UN %7.4f  s_MKT %7.4f  s_ESI %7.4f  L %8.4f", bn, g("s_UN", band = bn), g("s_MKT", band = bn), g("s_ESI", band = bn), g("L", band = bn))
  say("MARKETPLACE SPLIT (persons, millions): scenario sub %.4f unsub %.4f | base sub %.4f unsub %.4f", mk(sp_s, "all", "sub"), mk(sp_s, "all", "unsub"), mk(sp_b, "all", "sub"), mk(sp_b, "all", "unsub"))
  say("  dMKT_sub %+.4f, dMKT_unsub %+.4f, sum %+.6f vs coverage dMKT %+.6f", dMKT_sub, dMKT_unsub, dMKT_sub + dMKT_unsub, dMKT_cov)
  say("  denied persons: scenario sub %.3e, unsub %.4f | base sub %.4f, unsub %.4f | dMKT_sub_denied %+.4f, dMKT_unsub_denied %+.4f",
      mk(sp_s, "denied", "sub"), mk(sp_s, "denied", "unsub"), mk(sp_b, "denied", "sub"), mk(sp_b, "denied", "unsub"), dMKT_sub_den, dMKT_unsub_den)
  say("  net subsidized marketplace for non-denied persons (spillover, reported, not required to be zero): %+.4f; dMKT_unsub / L %+.4f; dMKT_unsub_denied / L %+.4f",
      dMKT_sub - dMKT_sub_den, dMKT_unsub / L, dMKT_unsub_den / L)

  # ---- Switch B: base Medicaid rates, non-compliers versus the procedural draw (modeled rows) ------------------------------------
  if (!is.null(b_sets)) {
    pm <- data.table::rbindlist(list(data.table::data.table(pid = bc$S$d$pid, wgt = bc$S$d$wgt, pmcd = bc$base_eval$sP[, "MCD"]),
                                     data.table::data.table(pid = bc$F$fam$mem$pid, wgt = bc$F$fam$mem$wgt, pmcd = p3_member_prob(bc$F, bc$base_eval$fP, "MCD"))))
    say("BASE MEDICAID RATES (modeled rows, weighted mean base probability of Medicaid/CHIP; equal eligible mass need not give equal modeled L):")
    for (nm in names(b_sets)) { x <- pm[pm$pid %in% b_sets[[nm]], ]
      say("  %-12s selected rows %5d; modeled rows %5d, modeled mass %.4f M, base Medicaid rate %.4f, base modeled Medicaid mass %.4f M",
          nm, length(b_sets[[nm]]), nrow(x), sum(x$wgt) / 1e6, if (nrow(x)) sum(x$wgt * x$pmcd) / sum(x$wgt) else NA_real_, sum(x$wgt * x$pmcd) / 1e6) }
  }

  # ---- grade (headline runs only) ------------------------------------------------------------------------------------------
  extra <- list(
    data.table::data.table(run = run, stat = c("mkt_scen_sub_all_m", "mkt_scen_unsub_all_m", "mkt_base_sub_all_m", "mkt_base_unsub_all_m", "mkt_scen_sub_denied_m", "mkt_scen_unsub_denied_m",
                                               "mkt_base_sub_denied_m", "mkt_base_unsub_denied_m", "dMKT_sub", "dMKT_unsub", "dMKT_sub_denied", "dMKT_unsub_denied", "dMKT_sub_nondenied",
                                               "dMKT_unsub_over_L", "dMKT_unsub_denied_over_L"),
                           unit_set = "all", convention = "esi_priority", band = "ALL", label = NA_character_,
                           value = c(mk(sp_s, "all", "sub"), mk(sp_s, "all", "unsub"), mk(sp_b, "all", "sub"), mk(sp_b, "all", "unsub"), mk(sp_s, "denied", "sub"), mk(sp_s, "denied", "unsub"),
                                     mk(sp_b, "denied", "sub"), mk(sp_b, "denied", "unsub"), dMKT_sub, dMKT_unsub, dMKT_sub_den, dMKT_unsub_den, dMKT_sub - dMKT_sub_den, dMKT_unsub / L, dMKT_unsub_den / L)),
    data.table::data.table(run = run, stat = c("held_constant_dual_adults_m", "denied_modeled_rows", "premium_iterations"), unit_set = "all", convention = "esi_priority", band = "ALL", label = NA_character_,
                           value = c(held_dual_m, length(denied_pid), if (spec$premium_loop == "solve") as.numeric(out$premiums$iterations) else NA_real_)))
  grade_txt <- "not graded (bracket or diagnostic run)"
  if (spec$headline && spec$switch == "A") {
    gr <- grade_A(g("s_UN")); grade_txt <- sprintf("Switch A: s_UN = %.4f -> %s (PASS 0.38-0.56; PARTIAL 0.32-0.38 or 0.56-0.62)", g("s_UN"), gr)
    extra[[length(extra) + 1]] <- data.table::data.table(run = run, stat = "grade_A", unit_set = "all", convention = "esi_priority", band = "ALL", value = g("s_UN"), label = gr)
  }
  if (spec$headline && spec$switch == "B") {
    gb <- grade_B(mk(sp_s, "denied", "sub"), dMKT_unsub, L, g("s_UN"), dMKT_unsub_den)
    grade_txt <- sprintf("Switch B: test1 denied subsidized = %.3e (<= 1e-9) %s; test2 dMKT_unsub/L = %.4f (<= 0.03) %s; test3 s_UN = %.4f (>= 0.80) %s -> %s; margins %s; dMKT_unsub_denied/L = %.4f",
                         mk(sp_s, "denied", "sub"), gb[[1]], gb$dMKT_unsub_over_L, gb[[2]], g("s_UN"), gb[[3]], gb$grade, paste(sprintf("%s %+.4g", names(gb$margins), gb$margins), collapse = ", "), gb$dMKT_unsub_denied_over_L)
    extra[[length(extra) + 1]] <- data.table::data.table(run = run, stat = "grade_B", unit_set = "all", convention = "esi_priority", band = "ALL", value = NA_real_, label = gb$grade)
  }
  if (bar_flag) grade_txt <- paste0(grade_txt, " | BAR NOT EFFECTIVE: CODE ERROR SUSPECTED (test 1 failed)")
  say("GRADE: %s", grade_txt)
  say("premium loop: %s", conv_note)
  tm$total_s <- proc.time()[["elapsed"]] - t_start
  say("TIMINGS: calibrate %.1f s, score_policy %.1f s, total %.1f s (one R process, pid %d)", tm$calibrate_s, tm$score_policy_s, tm$total_s, Sys.getpid())

  # ---- write (dated, never overwrite) --------------------------------------------------------------------------------------
  all_stats <- data.table::rbindlist(c(list(st), extra), use.names = TRUE)
  f_csv <- p3_out_path(out_dir, run, stamp, "csv"); f_md <- p3_out_path(out_dir, run, stamp, "md")
  data.table::fwrite(all_stats, f_csv)
  hd <- all_stats[unit_set == "all" & convention == "esi_priority" & band == "ALL" & stat %in% c("L", "dUN", "dMKT", "dESI", "dOFF", "s_UN", "s_MKT", "s_ESI", "s_OFF")]
  writeLines(c(sprintf("# p3 blind run %s (%s)", run, stamp), "",
               "Protocol: choice_model/output/p3_preregistration.md. Definitions: scope total, band ALL, annual MAGI FPL, unit_set all, convention esi_priority; millions of persons.", "",
               "## Grade", "", grade_txt, "", "## Headline statistics", "", "```", utils::capture.output(print(hd[, .(stat, value)], digits = 5)), "```", "",
               "All statistics (band, unit set, convention) are in the CSV: ", basename(f_csv), "", "## Log (count gate, hashes, conservation, split, timings)", "", "```", LOG, "```"), f_md)
  cat("wrote", f_csv, "and", f_md, "\n")
  invisible(all_stats)
}

`%+%` <- function(a, b) paste0(a, b)

# Run main unless sourced for the synthetic self-test (P3_BLIND_SOURCE_ONLY=1) or loaded interactively.
if (!interactive() && !nzchar(Sys.getenv("P3_BLIND_SOURCE_ONLY"))) p3_main(commandArgs(trailingOnly = TRUE))
