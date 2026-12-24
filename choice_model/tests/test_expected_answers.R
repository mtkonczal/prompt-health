# =============================================================================
# test_expected_answers.R: does the model still give the answers in expected_answers.csv?
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_expected_answers.R [options]
#   --cases=a,b     only these cases (default: all; names below)
#   --write         replace the saved answers for the cases run. Do this for a new policy, or when a change is meant to move results; commit it with that change.
#   --out=FILE      also save this run's answers
# Every number is computed here from the population files; nothing is read from saved results. Accounting and convergence are checked apart from
# the saved numbers, so a run that matches but doesn't add up still fails.
# Tolerances: 0.001 million people, $0.01 billion, 0.01 percentage points; projected years 0.005, $0.05 billion and 0.05 (looser solver limits).
# =============================================================================
suppressPackageStartupMessages(library(data.table)); setDTthreads(1L)
if (!exists("run_policy")) for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
if (!exists("literature_moments")) source("choice_model/calibration/moments.R")
args <- if (exists("test_args")) test_args else commandArgs(TRUE)
opt <- function(k, d = NULL) { h <- args[startsWith(args, paste0("--", k, "="))]; if (length(h)) sub("^[^=]*=", "", h[1]) else d }
file <- "choice_model/tests/expected_answers.csv"
cases <- list(
  baseline = NULL, literature = NULL,
  credits_permanent = list("credits_permanent", "full"), credits_permanent_gradual = list("credits_permanent", "year5"),
  credits_temporary = list("credits_temporary", "temporary"), credits_temporary_gradual = list("credits_temporary", "year3"),
  work_requirements = list("work_requirements", "full"), work_requirements_gradual = list("work_requirements", "year5"),
  public_option = list("public_option", "year10"), choice_act = list("choice_act", "year10"), mandate = list("mandate", "full"),
  medicare_buyin = list("medicare_buyin", "full"), medikids = list("medikids", "fixed"), medicare_for_america = NULL,
  projection_gradual = list(years = "2026:2027", employers = "gradual"), projection_full_2033 = list(years = "2033", employers = "full"))
todo <- strsplit(opt("cases", paste(names(cases), collapse = ",")), ",")[[1]]
if (length(bad <- setdiff(todo, names(cases)))) stop("Unknown case(s): ", paste(bad, collapse = ", "), call. = FALSE)

rows <- list(); broken <- character()
check <- function(ok, what) if (!isTRUE(ok)) { broken <<- c(broken, what); cat("BROKEN ", what, "\n") }
add <- function(case, measure, unit, value) rows[[length(rows) + 1L]] <<- data.table(case = case, measure = as.character(measure), unit = unit, value = as.numeric(value))
unit_of <- function(m) fifelse(grepl("_m$", m), "million", fifelse(grepl("_b$", m), "billion", "pct"))
say <- function(...) cat(format(Sys.time(), "%H:%M:%S"), sprintf(...), "\n")

one_year <- setdiff(todo, grep("^projection", names(cases), value = TRUE))
if (length(one_year)) { say("calibrating the 2026 baseline"); bc <- policy_base() }

if ("baseline" %in% todo) {
  b <- bc$base_eval; d <- bc$S$d; add("baseline", "loss_ratio", "ratio", bc$R0)
  cv <- policy_coverage(p2_coverage(bc$S, bc$F, b)); add("baseline", paste("coverage", cv$band, cv$group, sep = ":"), "million", cv$millions)
  check(abs(cv[band == "ALL", sum(millions)] - (sum(d$wgt) + sum(bc$F$fam$mem$wgt)) / 1e6) < 1e-6, "baseline: coverage adds up to the population")
  # Household detail that national totals can hide: one-person households by age, families by alternative.
  age <- cut(d$A_AGE, c(-Inf, 25, 34, 44, 54, Inf), labels = c("to 25", "26-34", "35-44", "45-54", "55 up"))
  t1 <- rowsum(b$sP * d$wgt / 1e6, as.character(age)); add("baseline", paste("singles", rep(rownames(t1), ncol(t1)), rep(colnames(t1), each = nrow(t1)), sep = ":"), "million", c(t1))
  hu <- bc$F$fam$hiu; add("baseline", paste("families", colnames(b$fP), sep = ":"), "million", colSums(b$fP * hu$W / hu$n_mod) / 1e6)
  check(max(abs(rowSums(b$sP) - 1)) < 1e-9 && max(abs(rowSums(b$fP) - 1)) < 1e-9, "baseline: choice probabilities add to one")
}
if ("literature" %in% todo) { say("literature moments"); m <- literature_moments(bc); add("literature", names(m), "moment", m) }

for (k in intersect(todo, names(cases)[vapply(cases, function(x) length(x) == 2L && is.null(names(x)), NA)])) {
  say("%s", k); out <- run_policy(bc, cases[[k]][[1]], cases[[k]][[2]]); r <- out$row
  v <- setdiff(names(r), c("policy", "label", "status", "employers", "coverage_sum_check", "converged")); v <- v[!is.na(unlist(r[, ..v]))]
  add(k, v, unit_of(v), unlist(r[, ..v]))
  check(r$converged, paste(k, "did not converge")); check(abs(r$coverage_sum_check) < 1e-6, paste(k, "coverage changes don't sum to zero"))
  if (!is.null(out$res$coverage)) { cv <- policy_coverage(out$res$coverage)[band != "ALL"]; add(k, paste("change", cv$band, cv$group, sep = ":"), "million", cv$change) }
  if (!is.null(out$res$ledger$cy)) {
    cy <- out$res$ledger$cy; add(k, paste0("ledger:", cy$line), "billion", cy$change_B)
    parts <- !grepl("^PTC outlays$|^PTC revenue reductions$|memo, not in net|^Net federal cost$", cy$line)
    check(abs(sum(cy$change_B[parts]) - cy$change_B[cy$line == "Net federal cost"]) < 0.05, paste(k, "budget lines don't add up to the net"))
  }
  rm(out); invisible(gc())
}
if ("medicare_for_america" %in% todo) {   # workers choose, every firm still offers: the plan, choice and dollar code together
  say("medicare_for_america"); x <- m4a_people(bc); y <- m4a_assign(x); Z <- m4a_setup2(bc, x, y); cfg <- m4a_config(); K <- m4a_choice_setup(bc, Z, cfg)
  check(m4a_gap(y) < 1e-6, "medicare_for_america: each person is in one place"); r <- m4a_choice_row(K, m4a_choice_solve(K, Z, m4a_choice_config(), cfg), cfg)
  v <- grep("_(m|b)$", names(r), value = TRUE); add("medicare_for_america", v, unit_of(v), unlist(r[, ..v]))
}
rm(list = intersect(c("bc", "K", "Z", "x", "y"), ls())); invisible(gc())

for (k in intersect(todo, c("projection_gradual", "projection_full_2033"))) {
  say("%s", k); x <- cases[[k]]; tag <- paste0("expected_", Sys.getpid()); f <- sprintf("choice_model/output/projection_aligned_%s.csv", tag); unlink(f)
  st <- projection_command(x$years, x$employers, tag); check(identical(as.integer(st), 0L) && file.exists(f), paste(k, "failed to run")); if (!file.exists(f)) next
  p <- fread(f)[!grepl("^(fast_|idx_|kappa_)", measure)]; unlink(c(f, sub("csv$", "progress", f)))
  add(k, paste(p$year, p$scenario, p$measure, sep = ":"), fifelse(grepl("_b$", p$measure), "billion_projected", fifelse(grepl("pct|factor|^R$|index", p$measure), "pct_projected", "million_projected")), p$value)
  w <- dcast(p[scenario == "perm_offers"], year ~ measure, value.var = "value")
  check(w[, max(abs(d_employer + d_medicaid + d_marketplace + d_outside - d_insured))] < 1e-6, paste(k, "coverage changes don't sum to zero"))
}

got <- rbindlist(rows)[!grepl("align_M", measure)]; stopifnot(!anyDuplicated(got[, .(case, measure)]), all(is.finite(got$value)))
if (!is.null(opt("out"))) fwrite(got, opt("out"))
if ("--write" %in% args) {
  if (length(broken)) stop("Not saved: accounting or convergence failed.", call. = FALSE)
  old <- if (file.exists(file)) fread(file)[!case %in% todo] else NULL
  fwrite(rbind(old, got)[order(match(case, names(cases)))][, value := signif(value, 10)], file); say("saved %d answers", nrow(got)); quit(save = "no")
}
tol <- c(million = 1e-3, billion = 1e-2, pct = 1e-2, ratio = 1e-4, moment = 1e-3, million_projected = 5e-3, billion_projected = 5e-2, pct_projected = 5e-2)
m <- merge(fread(file)[case %in% todo], got, by = c("case", "measure"), all = TRUE, suffixes = c("_expected", "_now"))
m[, gap := abs(value_now - value_expected)]; m[, ok := !is.na(gap) & gap <= tol[unit_expected]]
print(m[, .(answers = .N, wrong = sum(!ok), largest_gap = signif(max(gap, na.rm = TRUE), 2)), by = case])
if (any(!m$ok)) print(m[ok == FALSE][order(-gap)][1:min(.N, 40), .(case, measure, expected = value_expected, now = value_now)])
fail <- any(!m$ok) || length(broken) > 0; cat(if (fail) "FAILED\n" else "All answers match, and the accounts add up.\n"); quit(save = "no", status = as.integer(fail))
