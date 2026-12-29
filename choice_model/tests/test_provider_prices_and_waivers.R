# test_provider_prices_and_waivers.R: provider payment levels, state waiver money and the Basic Health Program in the budget lines.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_provider_prices_and_waivers.R
source("choice_model/tests/helpers.R")

prm <- cm_params()
stopifnot(prm$spend_scale == 1, prm$ledger_dual_cost_share == .25, prm$ledger_state_fmap, prm$ledger_bhp_1332,
          basename(prm$base_file) == "asec2026_persons_v6_areas.rds")

rates <- ledger_state_fmap()
per <- ledger_medicaid_per_enrollee()
groups <- c("aca_adult", "adult_other", "chip")
fmap_price <- ledger_medicaid_fed_price(groups, c(6L, 31L, 31L), per, rates)
stopifnot(isTRUE(all.equal(fmap_price, per$per_enrollee_total_memo[match(groups, per$group)] * c(.90, .5594, .6805))),
          ledger_state_fmap(2027)$medicaid_fmap[rates$GESTFIPS == 31L] == .5436)

provider <- provider_price_ratios()
src <- data.frame(cov_esi_adj = c(1L, 0L, 0L), cov_offmarket_adj = c(0L, 1L, 0L))
price <- mbi_member_price_ratios(src, provider)
stopifnot(identical(price$inp, c(1.82, 1.66, 1.60)), identical(price$fac, c(2.40, 2.53, 2.27)),
          identical(price$prof, c(1.29, 1.27, 1.22)))
scat <- setNames(lapply(MBI_CATS, function(x) matrix(0, 3L, 2L)), MBI_CATS)
scat$A_inp[] <- 10000
claims <- oop_medicare(scat, prm, price)$claims
stopifnot(isTRUE(all.equal(unname(claims[, 1]), 10000 / price$inp - prm$mbi_cost_share[["a_ded"]])))

states <- unname(p3_state_fips())
people <- data.frame(A_AGE = 35, GESTFIPS = states, fpl_proj = 150, magi_proj = 25000,
                     lawful_present = TRUE, lawful = TRUE, wgt = 10, cov_esi_adj = 0L,
                     bench_own = 8000, bench_share = 1, h = seq_along(states), rate_w = 1, tu_id = seq_along(states), fpl_proj_mkt = NA_real_,
                     fpl_ret = 150, magi_ret = 25000)
S <- list(d = people)
F <- list(fam = list(mem = transform(people, tu_id = 1000 + tu_id), hiu = transform(people, base21 = 8000)))
sched <- applicable_pct_schedules()
base <- ledger_bhp_1332(S, F, list(), 1, sched$current_law_2026)
policy <- ledger_bhp_1332(S, F, list(), 1, sched$enhanced)
lower <- ledger_bhp_1332(S, F, list(), .9, sched$current_law_2026)
future <- ledger_bhp_1332(S, F, list(), 1, sched$current_law_2026, 2027L)
waiver <- utils::read.csv("choice_model/data/section1332_reinsurance_2026.csv")
stopifnot(nrow(waiver) == 18L, base[["bhp"]] > 0, policy[["bhp"]] > base[["bhp"]], lower[["bhp"]] < base[["bhp"]],
          isTRUE(all.equal(base[["section1332"]] - future[["section1332"]], 4.238840409)),
          isTRUE(all.equal(lower[["section1332"]] - 4.238840409, .9 * sum(waiver$award_dollars) / 1e9)),
          future[["bhp"]] > base[["bhp"]])
# A child on Medicaid carries none of the contribution. An adult child filing with a parent, alone in the model, shares it.
one <- function(...) { r <- transform(people[1, ], ...); list(d = r) }
kid <- list(fam = list(mem = data.frame(A_AGE = c(35, 8), GESTFIPS = states[1], lawful = TRUE, wgt = 10, cov_esi_adj = 0L, pub = c(FALSE, TRUE), h = 1L, rate_w = c(1.2, 0.8),
  tu_id = 1000, fpl_proj_mkt = NA_real_, fpl_ret = 150, magi_ret = 25000), hiu = data.frame(base21 = 8000, fpl_proj = 150, magi_proj = 25000)))
x <- ledger_bhp_people(one(tu_id = 1), kid)
stopifnot(x$share[1] == 1, x$share[2] == 1, x$on_plan[2], !x$on_plan[3])
x <- ledger_bhp_people(one(tu_id = 1000, bench_own = 9600), kid)
stopifnot(all.equal(x$share[1:2], c(.5, .5)), sum(x$donor) == 2)
stopifnot(!ledger_bhp_people(one(affordable_esi = TRUE), kid)$donor[1])
# Donors come from the baseline: hypothetical offers in a policy state must not remove any.
gain <- S; gain$d$affordable_esi <- TRUE
stopifnot(all.equal(ledger_bhp_1332(gain, F, list(), 1, sched$current_law_2026, people = ledger_bhp_people(S, F)), base))
cat("PASS: foundation config, state matching, provider prices, and BHP/Section 1332 signs and timing\n")
