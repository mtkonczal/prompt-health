# choice_model/diagnosis/employer_loss.R: why do so many people leave employer coverage? (docs/employer_diagnosis.md). Diagnosis, NOT scores.
# No model file or locked setting changes. The on-exchange-only variant swaps one availability rule in memory, for this session only.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/diagnosis/employer_loss.R --part=1   (offers fixed)
#   ... --part=2   (employers responding)
#   ... --part=3   (credits tied to the public plan's price, RAND's rule; not S. 3599's. Also repeats enhanced credits after the solver fixes.)
source("choice_model/breadth/common.R")
part <- as.integer(sub("--part=", "", grep("^--part=", commandArgs(TRUE), value = TRUE))); stopifnot(part %in% 1:3)
OUT <- "results/diagnosis"

# Public plan off the exchange: replace the rule that allows it. Each pattern must be found exactly once, or stop.
swap <- function(f, old, new) { x <- deparse(f, width.cutoff = 500L); x1 <- paste(x, collapse = "\n"); n <- lengths(regmatches(x1, gregexpr(old, x1, fixed = TRUE)))
  stopifnot(n == 1L); eval(parse(text = sub(old, new, x1, fixed = TRUE)), envir = globalenv()) }
s_eval0 <- po_s_eval; f_eval0 <- po_f_eval
s_on <- swap(po_s_eval, "else !credit)", "else FALSE)"); f_on <- swap(po_f_eval, "!credit", "FALSE")
set_rule <- function(on_only) { po_s_eval <<- if (on_only) s_on else s_eval0; po_f_eval <<- if (on_only) f_on else f_eval0 }

bc <- breadth_base(); cl <- sch$current_law_2026; en <- sch$enhanced
plan <- function(q, statute = "current_law") po_config(rates = "rates_100_100", rho = 0, q_override = q, statute = statute)
q100 <- po_config(rates = "rates_100_100", rho = 0)$q
grp <- c("UN", "MCD", "ESI", "MKT", "OFF")
band <- function(x) cut(x, c(-Inf, 138, 250, 400, 600, Inf), c("<138", "138-250", "250-400", "400-600", "600+"), right = FALSE)

# Person changes (millions) by whether the unit has an employer offer, can get a credit in the scenario, and income.
# credit describes the unit while it keeps its offer, so it is left blank when employers respond: people who lose an offer may then get one.
split_rows <- function(res) {
  S <- res$state$S; F <- res$state$F; e <- res$eval
  g1 <- function(P) cbind(UN = P[, "UN"], MCD = P[, "MCD"], ESI = P[, "ESI"], MKT = rowSums(P[, c("mB", "mS", "mG")]), OFF = rowSums(P[, c("oB", "oS", "oG")])) * S$d$wgt / 1e6
  ds <- g1(e$sP) - g1(bc$base_eval$sP)
  df <- p2_family_groups(F, e$fP, e$fk)$esi_priority[, grp] - p2_family_groups(bc$F, bc$base_eval$fP, bc$base_eval$fk)$esi_priority[, grp]
  rbind(data.table(unit = "single", offer = bc$S$d$elig_esi %in% TRUE, credit = e$sp$ptc > 0, fpl = band(S$d$fpl), ds),
        data.table(unit = "family", offer = bc$F$fam$hiu$offer1 | bc$F$fam$hiu$offer2, credit = e$fp$ptc > 0, fpl = band(F$fam$hiu$fpl), df))[
          , lapply(.SD, sum), by = .(unit, offer, credit, fpl), .SDcols = grp]
}
# Lost offers by firm size and income. dv: change in the offer's value averaged over coworkers, recovered from the offer probabilities.
lost_offers <- function(res) {
  p_new <- res$offers$P_state$h; p_old <- res$offers$P0_state$h
  h <- eo_firm_rates(copy(bc$holders), readRDS(bc$prm$synthetic_firms_file)); k <- paste(h$src, h$pid, sep = "|"); stopifnot(setequal(k, names(p_new)))
  h[, `:=`(P1 = unname(p_new[k]), P00 = unname(p_old[k]))][, `:=`(kap = eo_worker_kappa(eo_kappa(bc$prm, "perm"), firm_size))]
  h[, `:=`(d = pmax(0, 1 - P1 / P00), dv = (qlogis(P1) - qlogis(P00)) / kap, frozen = P1 == P00)]
  h[, .(holders_m = sum(wgt) / 1e6, frozen_m = sum(wgt * frozen) / 1e6, lost_m = sum(wgt * d) / 1e6, mean_P0 = weighted.mean(P00, wgt),
        value_change_responding = if (any(!frozen)) weighted.mean(dv[!frozen], wgt[!frozen]) else 0), by = .(firm_size, wage)]
}
run <- function(name, sched, po, mode, on_only = FALSE) {
  set_rule(on_only); t0 <- proc.time()[["elapsed"]]
  spec <- list(label = name, sched_scen = sched, offers = list(mode = mode)); if (!is.null(po)) spec$po <- po
  res <- tryCatch(score_policy(bc, spec, include = c("state", "eval")), error = function(err) { cat("FAILED", name, conditionMessage(err), "\n"); NULL })
  if (is.null(res)) return(invisible())
  r <- breadth_row(res, name, if (on_only) "exchange only" else "as run", if (mode == "none") "fixed" else "respond"); r[, price_ratio := if (is.null(po)) NA_real_ else po$q]
  sr <- split_rows(res); if (mode != "none") sr <- sr[, credit := NA][, lapply(.SD, sum), by = .(unit, offer, credit, fpl), .SDcols = grp]
  sp <- cbind(policy = name, rule = r$version, offers = r$offers, sr)
  if (mode != "none") lost[[length(lost) + 1L]] <<- cbind(policy = name, rule = r$version, lost_offers(res))
  rows[[length(rows) + 1L]] <<- r; splits[[length(splits) + 1L]] <<- sp
  fwrite(rbindlist(rows), sprintf("%s/runs_part%d.csv", OUT, part)); fwrite(rbindlist(splits), sprintf("%s/split_part%d.csv", OUT, part))
  if (length(lost)) fwrite(rbindlist(lost), sprintf("%s/lost_offers_part%d.csv", OUT, part))
  cat(sprintf("%-28s %-14s %-8s %4.0fs  insured %+.2f  employer %+.2f  mkt %+.2f  off %+.2f  lost offers %.2f  net %+.1f\n", name, r$version, r$offers, proc.time()[["elapsed"]] - t0, r$insured, r$employer, r$marketplace, r$other_nongroup, r$offers_lost_m, r$net_federal_b))
}
rows <- list(); splits <- list(); lost <- list()
if (part == 1L) {
  run("CHOICE 32% cheaper", cl, plan(q100), "none")
  run("CHOICE 32% cheaper", cl, plan(q100), "none", TRUE)
  for (q in c(.95, .90, .80)) run(sprintf("CHOICE %.0f%% cheaper", 100 * (1 - q)), cl, plan(q), "none", TRUE)
  run("enhanced credits", en, NULL, "none")
} else if (part == 3L) {
  run("enhanced credits", en, NULL, "perm")                  # same as part 2 if the solver fixes changed nothing
  for (md in c("none", "perm")) for (q in c(q100, .80)) run(sprintf("CHOICE %.0f%% cheaper, credits follow public plan", 100 * (1 - q)), cl, plan(q, "po_benchmark"), md, TRUE)
} else {
  run("CHOICE 32% cheaper", cl, plan(q100), "perm")          # as in the draft round: should repeat -6.41M
  run("CHOICE 32% cheaper", cl, plan(q100), "perm", TRUE)
  run("enhanced credits", en, NULL, "perm")                  # should repeat -3.55M
  for (q in c(.90, .80)) run(sprintf("CHOICE %.0f%% cheaper", 100 * (1 - q)), cl, plan(q), "perm", TRUE)
}
