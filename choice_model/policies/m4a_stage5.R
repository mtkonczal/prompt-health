# choice_model/policies/m4a_stage5.R: Medicare for America, stage 5: employers decide whether to keep offering, then workers choose again. 2026 dollars, people under 65, one year,
# fully phased in, no long-term care. Cost rules, not predictions. NOT A SCORE.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/policies/m4a_stage5.R
# M4A_BC=<rds of policy_base()> skips the base build. Full set: bash choice_model/ops/run_m4a_stage5.sh
source("choice_model/policies/common.R"); ok <- function(x, m) { if (!isTRUE(x)) stop("FAILED: ", m, call. = FALSE); cat("ok:", m, "\n") }
f0 <- Sys.getenv("M4A_BC"); bc <- if (nzchar(f0)) readRDS(f0) else policy_base(); tick <- function(l) cat(sprintf("[%s: %.0fs]\n", l, proc.time()[["elapsed"]])); prm <- bc$prm; cfg <- m4a_config()
x <- m4a_people(bc); y <- m4a_assign(x); p <- as.data.table(readRDS(bc$p_file)); raw <- fread("data/raw/census_asec/asec2026_2026-11-24/csv/pppub26.csv", select = c("PH_SEQ", "A_LINENO", "LJCW", "ERN_VAL", "WEMIND"))
w <- m4a_workers(p, raw, M4A_WAGE_GROWTH); rh <- fread("results/policies/m4a_stage4_rho.csv"); fm <- m4a_firm_draw(w, rh[case == "Main", rho]); fm2 <- m4a_firm_draw(w, rh[case == "Strong clustering", rho]); fm3 <- m4a_firm_draw(w, rh[case == "Main", rho], seed = 7L)
size_it <- function(w, f, rule = c("both", "either")) { fp <- w$n * m4a_firm_mean(f, w$pay); if (match.arg(rule) == "both") w$n >= 100 & fp > 2e6 else w$n >= 100 | fp > 2e6 }
holder <- data.table(pid = p$pid, job = m4a_policyholder(p)); nl <- holder[!is.na(job) & p$cov_esi_adj %in% 1 & !(p$cov_esi_out %in% 1), .N, by = job]; w[, lives := nl$N[match(pid, nl$job)]]; raw[p, on = .(PH_SEQ, A_LINENO), pid := i.pid]; self <- merge(raw[LJCW %in% 5:6, .(pid)], p[cov_esi_own == 1 & NOEMP %in% 1:3, .(pid)], by = "pid")$pid   # self-employed owners with a plan at a firm under 100: treated as small firms
mtr <- p$pe_fed_payroll_mtr_wages[match(w$pid, p$pid)]; s2 <- fread("results/policies/m4a_stage2_medicaid_basis.csv")[g == "All"]; dol <- m4a_dollars(bc, x, y); ends_fed <- dol[grepl("Marketplace|Basic Health", line), sum(ends)] + s2$federal_now_b; ends_state <- s2$medicaid_now_b - s2$federal_now_b
# People with an offer in the model but no wage job last year (self-employed, or newly hired). No firm here, but their plan costs count in contributions and taxes.
hu0 <- bc$F$fam$hiu; op <- unique(c(hu0$pid1[hu0$offer1 & !(hu0$offer_imputed %in% TRUE)], hu0$pid2[hu0$offer2], hu0$held_pid1[cm_held_holder(hu0)], bc$S$d$pid[bc$S$d$elig_esi])); wx <- p[pid %in% setdiff(op, w$pid), .(pid, wgt, age = A_AGE, grp = ifelse(NOEMP %in% 1:3, 1L, 3L), cov = FALSE, own = TRUE, fam = FALSE, pay = 0, mtr = pe_fed_payroll_mtr_wages, wages = WSAL_VAL)]
single_large <- cm_esi_means(cm_esi_kff_table(prm))[tier == "single" & firm_class == "Large", total] * prm$esi_prem_growth_2026; tick("setup")

# One case. need = NULL: nobody drops. Returns a row and the pieces the checks use.
solve_case <- function(need, pref, f = fm, ch = m4a_choice_config(pref = pref), rule = "both", public_drop = FALSE, extend = TRUE, prior = NULL, only = NULL) {
  W <- copy(w); W[, is_large := size_it(W, f, rule)]; large <- W$pid[W$is_large]; kp <- m4a_employer(list(F = bc$F, S = bc$S, prm = prm, med_ratio = MR, small1 = FALSE, small2 = FALSE, small_s = FALSE), ch)$kp
  ext_for <- function(gone) if (!extend) NULL else W[is_large & offers & !own & full & age <= 64 & !(pid %in% gone), .(pid, amount = ch$min_share * single_large * kp)]
  # prior: what firms spend on coverage when nobody drops, and the full premium to start from. Built here when missing.
  gone <- numeric(0); dr <- NULL; start <- c(child = 4500, adult = 10200)
  if (!is.null(need)) { if (is.null(prior)) prior <- solve_case(NULL, pref, f, ch, rule, public_drop, extend)$prior; start <- prior$rate; dr <- m4a_drop_rule(W, f, prior$employer, need, public_drop = public_drop); if (!is.null(only)) dr$drop <- dr$drop & (W$is_large == (only == "large")); gone <- c(W$pid[dr$drop], if (is.null(only) || only == "small") self) }
  st <- m4a_after_drop(bc, x, y, cfg, gone, large, W, holder, ext_for(gone)); s <- m4a_choice_solve(st$K, st$Z, ch, cfg, start = start, tol = 0.5, tol_p = 1e-3); u <- m4a_firm_spend(W, st, s, ch, prm, gone); if (is.null(need)) prior <- list(rate = s$rate, employer = u$employer)
  d <- s$Z$d; r <- s$r; b <- function(v, k = !(d$cov_medicare_adj %in% 1)) sum((d$w * v)[k]) / 1e9; jm <- c(st$K$js, st$K$jf); esi <- setNames(numeric(nrow(x)), x$pid); esi[match(d$pid[jm], x$pid)] <- d$w[jm] - d$PUB[jm]; esi <- esi + ifelse(x$held, st$y$ESI, 0)
  pays <- W$is_large & ((W$private & !W$offers) | W$pid %in% gone); charge <- 0.08 * W$pay * pays; spend <- u$prem + u$sent + charge; today <- m4a_spend_today(W, st$K, bc, ch, prm)
  # Taxes. What the employer saves or adds is shared across the firm's payroll in proportion to pay; worker premiums change for the worker. Workers of every age, like the 8%.
  save_er <- (today$tot - today$ee) - (u$employer + charge); share_er <- W$pay * m4a_firm_mean(f, save_er) / m4a_firm_mean(f, W$pay); ux <- m4a_firm_spend(wx, st, s, ch, prm, gone); tx <- m4a_spend_today(wx, st$K, bc, ch, prm)
  old <- W$age >= 65; tw <- W$wgt * m4a_wage_tax(share_er, today$ee - u$ee, mtr, W$pay, W$pid %in% gone); tax <- (sum(tw) + sum(wx$wgt * m4a_wage_tax(tx$tot - tx$ee - ux$employer, tx$ee - ux$ee, wx$mtr, wx$wages, wx$pid %in% gone))) / 1e9; tax_check <- c(own = sum(W$wgt * save_er), shared = sum(W$wgt * share_er)) / 1e9; sent <- (sum(W$wgt * u$sent) + sum(wx$wgt * ux$sent)) / 1e9
  row <- data.table(employer_before_m = sum(x$ESI) / 1e6, employer_after_m = sum(esi) / 1e6, public_m = b(d$PUB / d$w) * 1e3, public_medicare_m = sum(d$PUB[d$cov_medicare_adj %in% 1]) / 1e6, held_with_other_offer_m = st$moved_alt_m, workers_dropped_m = sum(W$wgt[W$pid %in% gone & W$cov]) / 1e6, plan_b = b(r$plan) + b(cfg$admin * r$plan), premium_b = b(r$premium), contributions_b = b(r$contrib), excess_b = b(r$excess), charge_b = sum(W$wgt * charge) / 1e9, tax_b = tax, charge_65_b = sum((W$wgt * charge)[old]) / 1e9, tax_65_b = sum(tw[old]) / 1e9, ended_b = ends_fed,
    full_adult = s$rate[["adult"]], full_child = s$rate[["child"]], premium_ratio = kp)
  row[, net_federal_b := plan_b - premium_b - contributions_b - excess_b - charge_b - tax_b - ended_b][, state_ended_b := ends_state]
  # Only what the tables and checks use, so cases don't hold the household matrices in memory.
  list(row = row, people = data.table(pid = d$pid, w = d$w, PUB = d$PUB, mc = d$cov_medicare_adj %in% 1, plan = r$plan, premium = r$premium, contrib = r$contrib, excess = r$excess), employer = u$employer, today = today, prior = prior, drop = dr$drop, save = dr$save, is_large = W$is_large, esi = esi, gone = gone, sent = sent, tax_check = tax_check)
}
MR <- { Z0 <- m4a_setup2(bc, x, y); K0 <- m4a_choice_setup(bc, Z0, cfg); K0$med_ratio }; rm(Z0, K0, raw); invisible(gc())
needs <- list(`No firm drops` = NULL, `Drops if it saves 25%` = 0.25, `Drops if it saves 10%` = 0.10, `Drops if it saves anything` = 0); prefs <- c(`Marketplace value` = 0, Neutral = 1); ends <- c("No firm drops", "Drops if it saves anything")
run <- function(q, keep, ...) { pr <- NULL; out <- list(); for (k in keep) { z <- solve_case(needs[[k]], prefs[[q]], prior = pr, ...); pr <- z$prior; out[[k]] <- z }; out }

# --- One change at a time, both preferences, nobody drops and drops if it saves anything. M4A_SENS=<number> runs one setting in its own process and saves it, because a case
# peaks near 9 GB; M4A_SENS=combine puts them beside the main cases. See choice_model/ops/run_m4a_stage5.sh. -----------
ch0 <- function(q, ...) m4a_choice_config(pref = prefs[[q]], ...)
sens <- list(`Strong pay clustering in large firms` = function(q) list(f = fm2), `Another random draw` = function(q) list(f = fm3), `Large if 100 workers or payroll over $2M` = function(q) list(rule = "either"), `State and local governments may drop too` = function(q) list(public_drop = TRUE),
  `Today's employer prices, no added benefits` = function(q) list(ch = ch0(q, reprice = FALSE, extra = 0)), `Half the price cut reaches employer premiums` = function(q) list(ch = ch0(q, claims = 0.415)), `No contributions for uncovered full-time workers` = function(q) list(extend = FALSE))
which_one <- Sys.getenv("M4A_SENS")
if (grepl("^[0-9]+$", which_one)) { n <- names(sens)[as.integer(which_one)]; o <- rbindlist(lapply(names(prefs), function(q) { z <- do.call(run, c(list(q = q, keep = ends), sens[[n]](q))); rbindlist(lapply(ends, function(k) cbind(data.table(setting = n, preference = q, employers = k), z[[k]]$row))) }))
  fwrite(o, sprintf("choice_model/output/m4a_stage5_sens_%s.csv", which_one)); print(o[, .(setting, preference, employers, employer_after_m, charge_b, net_federal_b)], digits = 4); tick(n); quit(save = "no") }

# --- Main cases: two values for how much people like the public plan, four employer rules -----------------------------
main <- lapply(names(prefs), function(q) run(q, names(needs))); names(main) <- names(prefs); tick("main cases")
R5 <- rbindlist(lapply(names(prefs), function(q) rbindlist(lapply(names(needs), function(k) cbind(data.table(preference = q, employers = k), main[[q]][[k]]$row))))); print(t(R5), digits = 4)
for (q in names(prefs)) for (k in names(needs)) { z <- main[[q]][[k]]; got <- z$people[, sum(w * (contrib + excess))] / 1e9; if (abs(z$sent / got - 1) > 0.02) stop(sprintf("FAILED: %s, %s: employers sent $%.1fB, the plan got $%.1fB", q, k, z$sent, got)) }
ok(TRUE, "every case: contributions sent by employers match what the plan receives within 2%")
ok(R5[, max(abs(employer_after_m + public_m + public_medicare_m + sum(x$MIL + x$IHS + x$PAR) / 1e6 - sum(x$w) / 1e6))] < 1e-6, "everyone under 65 is in one place")
ok(all(R5[, diff(employer_after_m), by = preference]$V1 < 0), "employer coverage falls as the rule gets looser")
# Employer premiums today, on the ledger's terms (one average price, the ledger's own rate for two people, imputed offers in), against the ledger; then at the finer prices used here.
own_total <- function(plus, flat) { b2 <- list(F = bc$F, S = bc$S, base_eval = bc$base_eval); h <- copy(hu0); s <- copy(bc$S$d); if (flat) { h[, offer_imputed := offer_imputed & held_holder1 %in% TRUE]; for (k in 1:2) { h[[paste0("esi_tot_s", k)]] <- LEDGER_KFF$single_total * prm$esi_prem_growth_2026; h[[paste0("esi_tot_f", k)]] <- LEDGER_KFF$family_total * prm$esi_prem_growth_2026 }; s$esi_tot_s <- LEDGER_KFF$single_total * prm$esi_prem_growth_2026 }; b2$F$fam$hiu <- h; b2$S$d <- s
  id <- unique(c(h$pid1[h$offer1 & !(h$offer_imputed %in% TRUE)], h$pid2[h$offer2], h$held_pid1[cm_held_holder(h)], s$pid[s$elig_esi])); sum(p$wgt[match(id, p$pid)] * m4a_spend_today(data.table(pid = id, grp = 3L, cov = FALSE, fam = FALSE), NULL, b2, m4a_choice_config(plus_one = plus), prm)$tot) / 1e9 }
two <- if (isTRUE(prm$esi_ee1_tier) || isTRUE(prm$ledger_ee1_tier)) prm$esi_ee1_prem_ratio else 1   # two people on one plan, as a share of the family premium
led <- dol[grepl("Employer plan", line), before]; ok(abs(own_total(two, TRUE) / led - 1) < 0.015, sprintf("employer premiums today on the ledger's terms $%.0fB, the ledger's $%.0fB; at the prices used here $%.0fB", own_total(two, TRUE), led, own_total(NULL, FALSE)))
# Do firms' decisions hold up once workers have resettled? Costs recomputed for firms still offering, in the loosest case.
z <- main$Neutral[[4]]; W <- copy(w)[, is_large := z$is_large]; again <- m4a_drop_rule(W, fm, ifelse(z$drop, z$prior$employer, z$employer), 0); cat(sprintf("Workers at firms that would change their decision after workers resettle: %.1fM of %.1fM at offering firms\n", sum(w$wgt[again$drop != z$drop & w$offers]) / 1e6, sum(w$wgt[w$offers]) / 1e6))
T <- copy(W)[, `:=`(drop = z$drop, c0 = z$prior$employer)][, .(workers_m = sum(wgt) / 1e6, covered_m = sum(wgt * cov) / 1e6, drop_pct_of_covered = 100 * sum(wgt * cov * drop) / sum(wgt * cov), payroll_b = sum(wgt * pay) / 1e9, employer_cost_b = sum(wgt * c0) / 1e9), keyby = .(private, large = is_large, offers)]; print(T, digits = 3)
fwrite(R5, "results/policies/m4a_stage5_cases.csv"); fwrite(T, "results/policies/m4a_stage5_firms.csv")
# Which large firms drop: by average pay.
W[, `:=`(drop = z$drop, save = z$save, avg = m4a_firm_mean(fm, pay))]; P <- W[is_large & offers & private, .(covered_m = sum(wgt * cov) / 1e6, drop_pct = 100 * sum(wgt * cov * drop) / sum(wgt * cov), save_25_pct = 100 * sum(wgt * cov * (save > .25)) / sum(wgt * cov)), keyby = .(firm_average_pay = cut(avg, c(0, 4e4, 6e4, 8e4, 1e5, 1.25e5, Inf), dig.lab = 7))]; print(P, digits = 3); fwrite(P, "results/policies/m4a_stage5_by_pay.csv")
# Where the fall in employer coverage comes from: choice with every firm offering, then small firms stop (they do under any rule), then large ones too.
D <- rbindlist(lapply(names(prefs), function(q) { sm <- solve_case(0, prefs[[q]], prior = main[[q]][[1]]$prior, only = "small")$row$employer_after_m; a <- R5[preference == q]; a[employers != "No firm drops", .(preference, employers, choice_m = employer_before_m - a$employer_after_m[1], small_m = a$employer_after_m[1] - sm, large_m = sm - employer_after_m)] })); print(D, digits = 3); fwrite(D, "results/policies/m4a_stage5_sources.csv")
tc <- sapply(names(prefs), function(q) sapply(main[[q]], function(z) z$tax_check)); ok(max(abs(tc[c(1, 3, 5, 7), ] - tc[c(2, 4, 6, 8), ])) < 0.01 * max(tc), sprintf("sharing savings across a firm's payroll keeps the total (largest gap $%.1fB)", max(abs(tc[c(1, 3, 5, 7), ] - tc[c(2, 4, 6, 8), ]))))
# Partial enrollment: only this share of people uninsured today sign up. Their part of cost, premiums and contributions is taken out; the full premium is held.
part <- rbindlist(lapply(names(prefs), function(q) rbindlist(lapply(names(needs), function(k) rbindlist(lapply(c(1, 0.5, 0), function(j) { z <- main[[q]][[k]]; d <- z$people; r <- d; un <- x$UN[match(d$pid, x$pid)]; cut <- 1 - pmin(d$PUB, (1 - j) * un) / pmax(d$PUB, 1e-9); m <- !d$mc; v <- function(a) sum((d$w * a * (1 - cut))[m]) / 1e9
  data.table(preference = q, employers = k, sign_up = j, uninsured_m = sum(pmin(d$PUB, (1 - j) * un)) / 1e6, net_federal_b = z$row$net_federal_b - ((1 + cfg$admin) * v(r$plan) - v(r$premium) - v(r$contrib) - v(r$excess))) })))))); print(dcast(part, preference + employers ~ sign_up, value.var = "net_federal_b"), digits = 3); print(part[, .(uninsured_m = mean(uninsured_m)), by = sign_up]); fwrite(part, "results/policies/m4a_stage5_enrollment.csv"); tick("tables")
cat("MAIN CASES: ALL CHECKS PASSED\n")

