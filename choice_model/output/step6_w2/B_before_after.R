# Wave 2 item B: gainers' base offer value before (scenario universe) and after (base-world universe) the gain-base fix.
# EXPLORATORY (D74), L, fixed base factors (phi_base = 1), current-law schedule; score_policy() run to eo_scenario()'s first premium solve
# (solve_premiums mocked). Offer-value differences and counts only; no coverage, cost or take-up outcome is computed.
setwd("/Users/mtkonczal/Documents/GitHub/prompt-health")
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prm <- cm_params_from_config("choice_model/config/v02_literature.R")
bf <- cm_base_file(file = prm$base_file); cl <- applicable_pct_schedules()$current_law_2026
bc <- calibrate_baseline(readRDS(bf), prm, cl, p_file = bf); prm <- bc$prm
real_solve <- solve_premiums
pick <- function(w, t) ifelse(t$src == "s", w$s[t$row], ifelse(t$src == "f1", w$f1[t$row], w$f2[t$row]))
for (arm in c("WR", "RD")) {
  mod <- if (arm == "WR") p3_switch_b() else p3_switch_redeterm()
  cap <- NULL
  solve_premiums <- function(...) { fr <- parent.frame(); cap <<- mget(c("wb_nh", "gain", "phi_base", "sched_base"), envir = fr); stop("captured", call. = FALSE) }
  msg <- tryCatch({ score_policy(bc, list(sched_scen = cl, elig_modifier = mod, offers = list(mode = "perm"))); "" }, error = function(e) conditionMessage(e))
  solve_premiums <- real_solve
  stopifnot(identical(msg, "captured"))
  g <- cap$gain; nh <- g$nh
  w_old <- pick(eo_wtp(g$S, g$F, g$V0, prm, cap$sched_base, cap$phi_base, targets = nh[, .(src, row)]), nh)
  w_new <- cap$wb_nh; dd <- w_new - w_old; ch <- abs(dd) > 1
  hchg <- c(rowsum(as.integer(g$F$fam$mem$pub != bc$F$fam$mem$pub), g$F$fam$mem$h, reorder = TRUE)) > 0
  cu <- ifelse(nh$src == "s", g$S$d$elig_mcd[nh$row] != bc$S$d$elig_mcd[nh$row], hchg[nh$row])
  cat(sprintf("%s: gainers %d rows (%.2fM CPS weight); in units whose eligibility changed %d rows (%.3fM); base offer value moved by more than $1: %d rows (%.3fM)\n",
              arm, nrow(nh), sum(nh$wgt) / 1e6, sum(cu), sum(nh$wgt[cu]) / 1e6, sum(ch), sum(nh$wgt[ch]) / 1e6))
  if (any(ch)) cat(sprintf("   among moved: after minus before, weighted mean %+.0f dollars, weighted mean absolute %.0f, range [%+.0f, %+.0f]; moved outside changed units: %d rows\n",
                           weighted.mean(dd[ch], nh$wgt[ch]), weighted.mean(abs(dd[ch]), nh$wgt[ch]), min(dd[ch]), max(dd[ch]), sum(ch & !cu)))
  cat(sprintf("   all gainers: weighted mean after minus before %+.2f dollars\n", weighted.mean(dd, nh$wgt)))
  rm(cap, g); invisible(gc())
}
