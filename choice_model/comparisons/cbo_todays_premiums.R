# =============================================================================
# cbo_todays_premiums.R: what CBO's September 2025 score of permanent enhanced credits would be at later premiums. The memo is docs/cbo_and_our_number.html.
# Arithmetic on published numbers: no model run, and not CBO's estimate. Runs in a second.
#   Rscript choice_model/comparisons/cbo_todays_premiums.R [--out=results/cbo_todays_premiums]
# Prints every table and figure, and saves the tables in --out. Needs the packages dplyr, tidyr, readr and knitr.
# Inputs: choice_model/data/cbo_todays_premiums_inputs.csv, one row per number with its source, and results/v041/. A few published series are typed below
# with their sources in comments. The KFF state file isn't copied into the repo; the one check that needs it is skipped without it. Premium paths: A = what CBO probably used in 2025 (not published), B = CBO's February 2026 baseline, C = actual 2026 and
# 2027 premiums, then CBO's growth. PROMPT = the path our own ten-year score uses.
# =============================================================================
suppressPackageStartupMessages({library(dplyr); library(tidyr); library(readr)})
if (!file.exists("choice_model/settings.R")) stop("Run this from the top folder of the repository.", call. = FALSE)
Y <- 2026:2035; OUT <- sub("^--out=", "", c(grep("^--out=", commandArgs(TRUE), value = TRUE), "results/cbo_todays_premiums")[1]); dir.create(OUT, showWarnings = FALSE, recursive = TRUE)
inp <- read_csv("choice_model/data/cbo_todays_premiums_inputs.csv", show_col_types = FALSE, col_types = cols(key = "c"))
v <- function(i) {d <- inp[inp$item == i, ]; stopifnot(nrow(d) > 0, !anyDuplicated(d$key)); setNames(d$value, d$key)}
byyear <- function(i) unname(v(i)[as.character(Y)])                          # 2026 to 2035
show <- function(name, x, digits = 1) {cat("\n@@", name, "\n", sep = ""); print(knitr::kable(x, format = "pipe", digits = digits)); cat("@@end\n"); write_csv(x, file.path(OUT, paste0(name, ".csv")))}
chain <- function(start, growth) start * cumprod(1 + growth / 100)          # growth in percent

# ---- 1. Benchmark paths, single age 40, nominal $ a month ----
k <- function(y) v("kff_benchmark")[[as.character(y)]]
g <- function(y) v("cbo_feb2026_benchmark_growth")[as.character(y)]
g23 <- c(3.9, 5.9, 4.9, 9.2, 9.3, 5.0, 5.0, 4.7, 4.4, 4.6, 4.9)             # CBO 59273, Figure 8, benchmark, 2023-33
p23 <- c(5.9, 5.5, 4.7, 4.3, 4.4, 4.6, 4.8, 5.0)                            # same figure, private spending per enrollee, 2026-33
sp25 <- byyear("cbo_private_growth_b2025")                                  # CBO's spring 2025 model run
P <- list(
  A_best = byyear("path_best"), A_low = byyear("path_low"), A_high = byyear("path_high"), A_june24 = byyear("path_june2024"),
  A_sep23 = chain(k(2022), c(g23, g(2034:2035)))[4:13],                     # ends in 2033; extended at CBO's February 2026 rates
  A_spring25 = chain(k(2025), sp25 + c(g23[4:11] - p23, 0, 0)),             # actual 2025, spring 2025 private growth, 2023's extra Marketplace growth
  B = chain(k(2026), c(0, g(2027:2035))), C = c(k(2026), chain(k(2027), c(0, g(2028:2035)))), PROMPT = k(2026) * byyear("prompt_bench_factor") * byyear("prompt_idx_H"))
P$A_spring25_rule <- P$A_spring25 * (1 - .026)                              # less CBO's 2.6% for the proposed 2025 rule
P$C_converge <- P$B + (P$C - P$B) * c(1, 1, 2/3, 1/3, rep(0, 6))           # premiums drift back to CBO's path by 2030
ratio <- cumprod(1 + sp25 / 100) / cumprod(1 + byyear("cbo_private_growth_b2024") / 100); ratio[is.na(ratio)] <- tail(ratio[!is.na(ratio)], 1)   # the 2024 run ends in 2034
P$A_fast <- P$A_best * ratio                                               # best path plus CBO's spring 2025 update to private spending growth
stopifnot(all(lengths(P) == 10)); P <- lapply(P, unname)
show("paths", tibble(year = Y, `A best` = P$A_best, `A best, faster growth` = P$A_fast, `A low` = P$A_low, `A high` = P$A_high, `June 2024` = P$A_june24, `Sept 2023` = P$A_sep23, `Spring 2025 rebuild` = P$A_spring25, `Rebuild less 2.6%` = P$A_spring25_rule, B = P$B, C = P$C, PROMPT = P$PROMPT), 0)

# ---- 2. People, premium drop, age ----
sub <- byyear("cbo_subsidized"); bhp <- byyear("cbo_basic_health_program"); E0 <- sub + .95 * bhp   # the Basic Health Program is paid 95% of the credit (60523, note c)
ins <- c(2, 3.5, 3.7, 3.6, 3.6, 3.5, 3.6, 3.7, 3.8, 3.8)                    # 61734, Table 2, people gaining insurance
N0 <- 7.9 * 10 * ins / sum(ins)                                             # 7.9M a year on average (May 2025 email), spread by that pattern
d0 <- c(.024, rep((10 * .076 - .024) / 9, 9))                               # 61734 p. 3: 2.4% in 2026, 7.6% average for 2026-35
curve <- c(rep(.765, 15), .833, .859, .885, .913, .941, .970, 1, 1, 1, 1, 1.004, 1.024, 1.048, 1.087, 1.119, 1.135, 1.159, 1.183, 1.198, 1.214, 1.222, 1.230, 1.238, 1.246, 1.262, 1.278, 1.302, 1.325, 1.357, 1.397,
           1.444, 1.5, 1.563, 1.635, 1.706, 1.786, 1.865, 1.952, 2.040, 2.135, 2.230, 2.333, 2.437, 2.548, 2.603, 2.714, 2.810, 2.873, 2.952, 3)   # federal default curve, ages 0-64
band <- c(Age_0_17 = mean(curve[1:18]), Age_18_25 = mean(curve[19:26]), Age_26_34 = mean(curve[27:35]), Age_35_44 = mean(curve[36:45]), Age_45_54 = mean(curve[46:55]), Age_55_64 = mean(curve[56:65]), Age_GE65 = 3)
af <- function(n) sum(n * band[names(n)]) / sum(n) / 1.278; a25 <- v("cms_age_2025"); a26 <- v("cms_age_2026"); stopifnot(setequal(names(a25), names(band)), setequal(names(a26), names(band)))
tot26 <- function(x) v("cms_total_2026")[[x]]
a0 <- af(a26); show("age", tibble(group = c("All 2026 plan selections (used)", "All 2025 plan selections", "Net change, 2025 less 2026"), factor = c(a0, af(a25), af(a25 - a26))), 3)

# ---- 3. The formula ----
fy <- function(x) .75 * x[2:10] + .25 * x[1:9]                              # fiscal 2027-35 from calendar 2026-35
# Added cost = 12a x {(N + E) x [H(1 - dH) - A(1 - d)] x (1 - k1) - E x (H - A) x (1 - k0)}. dH: the policy's total premium drop at the new prices (d if the response is fixed).
# rho: share of H - A the policy reverses, another way to set dH. k1, k0: pass-through lost to $0 bronze plans with and without the policy. off: share returned by the employer offset. $ billions.
reprice <- function(hi = "C", lo = "A_best", N = N0, E = E0, d = d0, a = a0, rho = 0, k1 = 0, k0 = k1, dH = NULL, off = 0, full = FALSE) {
  H <- P[[hi]]; A <- P[[lo]]; pol <- if (is.null(dH)) (1 - d) * (H - A) * (1 - rho) else H * (1 - dH) - A * (1 - d)
  u <- 12 * a / 1000 * (1 - off); new <- u * N * pol * (1 - k1); old <- u * E * (pol * (1 - k1) - (H - A) * (1 - k0)); cy <- new + old
  if (full) tibble(year = Y, dB = H - A, N, E, d = 100 * d, a, new, old, calendar = cy, fiscal = c(NA, fy(cy))) else sum(fy(cy))
}
new_old <- function(...) {x <- reprice(..., full = TRUE); c(new = sum(fy(x$new)), old = sum(fy(x$old)))}
CBO <- (349811 - 23417) / 1000                                               # 61734, Table 1
NOW <- read_csv("results/v041/permanent_credits_2026_2036.csv", show_col_types = FALSE) |> filter(year %in% 2027:2035) |> pull(net_fy_b) |> sum()   # our score
 GAP <- NOW - CBO; cat("\nCBO FY2027-35:", CBO, " gap:", GAP, "\n")
cat("Averages 2027-35: N", mean(N0[-1]), " E", mean(E0[-1]), " d", d0[2], "\n")
Alab <- c(A_best = "Best (July 2024 table, adjusted)", A_fast = "Best, with faster spending growth", A_low = "Low", A_high = "High", A_june24 = "June 2024 as published", A_sep23 = "September 2023", A_spring25 = "Spring 2025 rebuild", A_spring25_rule = "Rebuild less 2.6%")
show("grid", tibble(`Path A` = Alab, `Average $, 2027-35` = sapply(names(Alab), \(p) mean(P[[p]][-1])), `B adds` = sapply(names(Alab), \(p) reprice("B", p)), `C adds` = sapply(names(Alab), \(p) reprice("C", p)), `PROMPT's path adds` = sapply(names(Alab), \(p) reprice("PROMPT", p))) |>
  mutate(`B, % of gap` = 100 * `B adds` / GAP, `C, % of gap` = 100 * `C adds` / GAP), 0)
for (h in c("B", "C")) {show(paste0("year", h), reprice(h, full = TRUE) |> rename(`Change in benchmark` = dB, `d, %` = d, `Age factor` = a, `New credits` = new, `Already subsidized` = old, Calendar = calendar, Fiscal = fiscal), 2); cat(h, "central", reprice(h), " pieces", new_old(h), "\n")}

# ---- 4. Reversal and break-even ----
rs <- 1 - E0 / ((N0 + E0) * (1 - d0)); cat("\nbreak-even rho by year:", round(100 * rs, 1), "\n")
be <- sapply(c("B", "C"), \(h) uniroot(\(r) reprice(h, rho = r), c(0, 1))$root); be23 <- sapply(c("B", "C"), \(h) uniroot(\(r) reprice(h, "A_sep23", rho = r), c(0, 1))$root); cat("break-even, nine years: B, C", round(100 * be, 1), " on Sept 2023:", round(100 * be23, 1), "\n")
# the policy's total premium drop implied by rho, 2027-35 average benchmark
dtot <- function(h, r, lo = "A_best") {H <- mean(P[[h]][-1]); A <- mean(P[[lo]][-1]); 100 * (1 - (1 - d0[2]) * (1 - r * (H - A) / H))}
R_ <- c(0, .1, .2, .3, .36, .5)
show("reversal", tibble(`Reversed, %` = 100 * R_, `C, best A` = sapply(R_, \(r) reprice("C", rho = r)), `Total drop, %` = sapply(R_, \(r) dtot("C", r)), `C, faster growth A` = sapply(R_, \(r) reprice("C", "A_fast", rho = r)), `C, high A` = sapply(R_, \(r) reprice("C", "A_high", rho = r)), `B, best A` = sapply(R_, \(r) reprice("B", rho = r)), `B, faster growth A` = sapply(R_, \(r) reprice("B", "A_fast", rho = r))))
cat("break-even with faster growth A: B, C", sapply(c("B", "C"), \(h) uniroot(\(r) reprice(h, "A_fast", rho = r), c(0, 1))$root), "; total drop at break-even: C best", dtot("C", be[2]), " C fast", dtot("C", be[2], "A_fast"), " B best", dtot("B", be[1]), "\n")
# Milliman, October 2026, Figure 1: 2025 premium 432, 2026 premium 511, morbidity 47
p25 <- 293 + 73 + 44 + 14 + 8; p26 <- 350 + 84 + 49 + 18 + 10; stopifnot(p25 == 432, p26 == 511); mil <- 47 / p26; milrise <- 47 / (p26 - 47)
cat("Milliman: drop if the 47 is removed", mil, "; rise it represents", milrise, "; share of increase", 47 / 79, "; first version used", 47 / 479, "\n")
later <- 1 - (1 - d0[2]) / ((1 + milrise) / 1.043)                          # if CBO's 4.3% for 2026 is the like-for-like comparison and the excess stays
yr <- function(x26, x) c(x26, rep(x, 9))
ev <- tribble(~Reading, ~d26, ~d27, "Response fixed at CBO's", d0[1], d0[2], "Milliman's $47, 2026 only", mil, d0[2], "Milliman's $47, every year", mil, mil, "Half of Milliman's $47, every year", mil / 2, mil / 2, "Milliman's excess over CBO's 2026 figure, kept every year", mil, later) |> rowwise() |>
  mutate(`Drop in 2026, %` = 100 * d26, `Drop from 2027, %` = 100 * d27, `C, best A` = reprice("C", dH = yr(d26, d27)), `C, faster growth A` = reprice("C", "A_fast", dH = yr(d26, d27)), `B, best A` = reprice("B", dH = yr(d26, d27)), `B, faster growth A` = reprice("B", "A_fast", dH = yr(d26, d27))) |> ungroup() |> select(-d26, -d27)
show("milliman", ev)
# lit_11 (Literature): points of the 26.4% average 2026 increase due to expiration, and how far 2027 premiums fall if all of it reverses. 2027's drop is carried through 2035.
l26 <- c(2.6, 5.5, 10.3) / 126.4; l27 <- c(2.1, 5.2, 11.4) / 100; exc <- (1 / (1 - l27)) / 1.077
lt <- tibble(Reading = c("Low", "Best", "High", "High, with CBO's later build-up on top"), d26 = c(l26, l26[3]), d27 = c(l27, 1 - (1 - d0[2]) / exc[3])) |> rowwise() |>
  mutate(`Drop in 2026, %` = 100 * d26, `Drop from 2027, %` = 100 * d27, `C, best A` = reprice("C", dH = yr(d26, d27)), `C, faster growth A` = reprice("C", "A_fast", dH = yr(d26, d27)), `B, best A` = reprice("B", dH = yr(d26, d27)), `B, faster growth A` = reprice("B", "A_fast", dH = yr(d26, d27))) |> ungroup() |> select(-d26, -d27)
show("insurer_filings", lt)
dz <- sapply(c("A_best", "A_fast"), \(p) uniroot(\(x) reprice("C", p, dH = yr(d0[1], x)), c(0, .5))$root); cat("constant drop from 2027 that makes C zero:", dz, "\n")
pt1 <- sapply(c("A_best", "A_fast"), \(p) reprice("C", p, dH = yr(d0[1], d0[2] + .01)) - reprice("C", p)); cat("each extra point of drop, 2027 on, changes C by", pt1, "\n")
cat("growth 2025-27, KFF:", k(2027) / k(2025) - 1, " A best 2027 over actual 2025:", P$A_best[2] / k(2025) - 1, " CBO private 2026-27:", prod(1 + v("cbo_feb2026_private_growth")[c("2026", "2027")] / 100) - 1, "\n")
cat("C over A best, 2026, 2027, average:", P$C[1] / P$A_best[1] - 1, P$C[2] / P$A_best[2] - 1, mean(P$C[-1]) / mean(P$A_best[-1]) - 1, " B:", P$B[2] / P$A_best[2] - 1, mean(P$B[-1]) / mean(P$A_best[-1]) - 1, "\n")

# ---- 5. Sensitivities, one at a time then together ----
bz <- 1 - v("kff_bronze")[["2027"]] / k(2027); shr10 <- tot26("Cnsmr_Prm_Aftr_APTC_LTEQ10") / tot26("Cnsmr"); capmax <- .30 * bz; cap0 <- shr10 * bz; cat("\nbronze below benchmark:", bz, " $10-or-less share 2026:", shr10, " cap loss with policy:", capmax, " without:", cap0, "\n")
insD <- c(2.2, 3.7, rep((3.8 * 9 - 2.2 - 3.7) / 7, 8)); ND <- 79 * insD / sum(insD); Nflat <- c(N0[1], rep(7.9, 9)); cat("N 2027-35: used", mean(N0[-1]), "; December 2024 letter's pattern", mean(ND[-1]), "; flat 7.9\n")
st <- v("cms_state_2026"); w2 <- sum(st * v("kff_benchmark_2026_state")[names(st)]) / (k(2026) * tot26("Cnsmr")); aNY <- a0 * (1 - w2) + w2; cat("New York and Vermont share of benchmark dollars:", w2, " age factor", aNY, "\n")
off_emp <- 1.523983 / 7.517678   # offset over credits, PROMPT 2030 control less level (prompt_2030_* in the inputs file)
S <- list(`Central inputs` = list(), `N of 7.9M in every year from 2027` = list(N = Nflat), `N of 7.0M average` = list(N = N0 * 7 / 7.9), `N of 8.5M average` = list(N = N0 * 8.5 / 7.9), `E 30% higher` = list(E = E0 * 1.3), `Basic Health Program at 100%` = list(E = sub + bhp), `Basic Health Program left out` = list(E = sub),
  `Age factor, New York and Vermont community rated` = list(a = aNY), `Age factor 1.12 (slope inside CBO's tables)` = list(a = 1.12), `Age factor 1.0 (everyone 40)` = list(a = 1), `Age factor 1.33 (net leavers)` = list(a = af(a25 - a26)),
  `Bronze cap: 30% of enrollees, with and without the policy` = list(k1 = capmax), `Bronze cap: 30% with the policy, 27% without` = list(k1 = capmax, k0 = cap0), `Bronze cap: 30% with the policy, none without` = list(k1 = capmax, k0 = 0), `Employer offset returns 20%` = list(off = off_emp))
two <- \(h, s) sapply(c("A_best", "A_fast"), \(p) do.call(reprice, c(list(hi = h, lo = p), s)))
sens <- tibble(Change = names(S), `C, best A` = sapply(S, \(s) two("C", s)[1]), `C, faster growth A` = sapply(S, \(s) two("C", s)[2]), `B, best A` = sapply(S, \(s) two("B", s)[1]), `B, faster growth A` = sapply(S, \(s) two("B", s)[2]))
sens <- bind_rows(sens, tibble(Change = "Premiums drift back to B by 2030", `C, best A` = reprice("C_converge"), `C, faster growth A` = reprice("C_converge", "A_fast"))); show("sensitivities", sens, 0)
st <- list(`High A, everything else central` = list(lo = "A_high"), `High A, age factor 1.12` = list(lo = "A_high", a = 1.12), `High A, bronze cap 30% and 27%` = list(lo = "A_high", k1 = capmax, k0 = cap0), `Faster-growth A, age factor 1.12, bronze cap 30% and 27%` = list(lo = "A_fast", a = 1.12, k1 = capmax, k0 = cap0), `High A, bronze cap with the policy only` = list(lo = "A_high", k1 = capmax, k0 = 0), `Low end of range: high A, age factor 1.12, bronze cap 30% and 27%` = list(lo = "A_high", a = 1.12, k1 = capmax, k0 = cap0), `The same with the employer offset returning 20%` = list(lo = "A_high", a = 1.12, k1 = capmax, k0 = cap0, off = round(off_emp, 4)), `Low stack: high A, N 7.0M, age 1.12, cap with the policy only` = list(lo = "A_high", N = N0 * 7 / 7.9, a = 1.12, k1 = capmax, k0 = 0),
  `Low A, everything else central` = list(lo = "A_low"), `High stack: low A, N 8.5M, age 1.33, no cap` = list(lo = "A_low", N = N0 * 8.5 / 7.9, a = af(a25 - a26)))
show("combinations", tibble(Case = names(st), `C adds` = sapply(st, \(s) do.call(reprice, c(list(hi = "C"), s))), `B adds` = sapply(st, \(s) do.call(reprice, c(list(hi = "B"), s)))), 0)

# ---- 6. Contribution schedule, enrollment ----
a1 <- read_csv("choice_model/data/cbo_62539_premium_tax_credits.csv", show_col_types = FALSE) |> filter(fiscal_year %in% Y); cr <- 1000 * (a1$outlays_b + a1$revenue_reduction_b) / sub
ccl <- 12 * a0 * P$B - cr; nhe <- c(mkt = 149.5, private = 1644.6, medigap = 38.3); sh <- nhe[["mkt"]] / (nhe[["private"]] - nhe[["medigap"]])   # NHE Table 21, 2024, $ billions
idx <- sapply(c("B", "C"), \(h) {r <- P[[h]] / P$A_best - 1; sum(fy(c(0, (sh * r[1:9]) * ccl[2:10] * E0[2:10] / 1000)))}); cat("\ncredit per subsidized 2027:", cr[2], " implied contribution 2027:", ccl[2], " Marketplace share of index:", sh, " indexing adds B, C:", idx, "\n")
fp <- c(1.25, 1.75, 2.25, 2.75, 3.5); n <- unname(v("cms_income_2026")[c("FPL_100_150", "FPL_150_200", "FPL_200_250", "FPL_250_300", "FPL_300_400")]); pc <- approx(c(0, 1.3299, 1.33, 1.5, 2, 2.5, 3, 4), c(2.1, 2.1, 3.14, 4.19, 6.6, 8.44, 9.96, 9.96), fp)$y; pe <- approx(c(0, 1.5, 2, 2.5, 3, 4), c(0, 0, 2, 4, 6, 8.5), fp)$y
keep <- sum(n * fp * pe) / sum(n * fp * pc); gain <- ccl[2] * (1 - keep) - d0[2] * 12 * a0 * P$B[2]; cat("enhanced contribution as share of current law:", keep, "; per extra person already subsidized, 2027: $", gain, "; per person moved from new to current: $", -cr[2], "\n")

# ---- 7. Checks ----
rd <- function(t) v(paste0("prompt_2030_", t))[c("credits", "offset", "net", "mkt")]   # two PROMPT runs that differ only in premiums
i <- 5; dP <- P$PROMPT[i] * (1 - 697 / 773); own <- 12 * a0 * dP / 1000 * (N0[i] * (1 - d0[i]) - E0[i] * d0[i]); cat("\nPROMPT 2030, control less level:", rd("control") - rd("level"), " dB", dP, " formula", own, "\n")
# CBO 60523: annual benchmark at 21 and average credit per subsidized enrollee, 2027-34, June 2024 and February 2026 baselines
Yc <- 2027:2034; b1 <- c(5630, 5860, 6090, 6310, 6600, 6870, 7120, 7470); b2 <- c(5950, 6180, 6460, 6860, 7170, 7460, 7720, 8120); c1 <- c(7260, 7550, 7840, 8120, 8540, 8870, 9230, 9360); c2 <- c(7230, 7550, 7930, 8440, 8830, 9170, 9440, 9920)
stopifnot(max(abs(b2 * 1.278 / 12 / P$B[2:9] - 1)) < .005, max(abs(b1 * 1.278 / 12 / P$A_june24[2:9] - 1)) < .005)
as <- a0 * 1.278; pt <- tibble(year = Yc, `Benchmark rise, %` = 100 * (b2 / b1 - 1), `Full pass-through, $` = as * (b2 - b1), `Rise in published credit, $` = c2 - c1, `Rise in spending per enrollee, $` = cr[2:9] - 1000 * c(101, 104, 106, 108, 113, 118, 125, 130)/c(14.1, 13.8, 13.7, 13.4, 13.4, 13.4, 13.8, 13.9), `Missing, published, $` = as * (b2 - b1) - (c2 - c1)); show("passthrough", pt, 0)
pr <- sum(c2 - c1) / sum(as * (b2 - b1)); prs <- sum(pt[[5]]) / sum(pt[[3]]); cat("\npass-through 2027-34: published", pr, " spending", prs, " mean missing", mean(pt[[6]]), "\n")
pov <- 15650; cb <- fp * pov * pc / 100; low <- n[1] / sum(n); hi_c <- sum(n[-1] * cb[-1]) / sum(n[-1]); top <- 9.96 / (8.65 + (9.11 - 8.65) / 9)     # top percentage: IRS 2026 against CBO's June 2024 path for 2026
sched <- mean(as * b1 - c1) * (top - 1); fall <- 1 - mean(sub[2:9]) / mean(c(14.1, 13.8, 13.7, 13.4, 13.4, 13.4, 13.8, 13.9)); newlow <- max(0, (low - fall) / (1 - fall))
cat("top percentage ratio", top, " schedule effect $", sched, " enrollment fall", fall, " share at or below 150%:", low, "->", newlow, " contribution low/high $", cb[1], hi_c, " largest income-mix effect $", (low - newlow) * (hi_c - cb[1]), "\n")
# effective age factor inside each table: credits rise with the benchmark, less contributions growing 2 to 4% a year
slope <- function(b, cc, gr) {f <- (1 + gr)^(length(b) - 1) - 1; c0 <- as * b[1] - cc[1]; (cc[length(b)] - cc[1] + c0 * f) / (b[length(b)] - b[1]) / 1.278}
cat("effective age factor: June 2024", sapply(c(.02, .03, .04), \(z) slope(b1, c1, z)), " Feb 2026", sapply(c(.02, .03, .04), \(z) slope(b2, c2, z)), "\n")
cat("C and B with observed pass-through applied to everything:", reprice("C", k1 = 1 - pr), reprice("B", k1 = 1 - pr), " with age factor 1.12:", reprice("C", a = 1.12), reprice("B", a = 1.12), "\n")
miss <- mean(pt[[6]]); mix <- (low - newlow) * (hi_c - cb[1]); left <- miss - sched - c(0, mix); capd <- capmax * mean(as * (b2 - b1)); aged <- max(0, left[1] - capd) / mean(as * b2)
cat("leftover after contributions, and after the largest income mix: $", left, "; of which $0 bronze at most $", capd, "; rest as a younger mix lowers the age factor by", 100 * aged, "%\n")
cat("C and B: bronze cap only", reprice("C", k1 = capmax), reprice("B", k1 = capmax), "; cap and younger mix", reprice("C", k1 = capmax, a = a0 * (1 - aged)), reprice("B", k1 = capmax, a = a0 * (1 - aged)), "; whole leftover as lost pass-through", reprice("C", k1 = left[1] / mean(as * (b2 - b1))), reprice("B", k1 = left[1] / mean(as * (b2 - b1))), "\n")
m26 <- as * 5880 - 7060; cat("2026: missing $", as * (5880 - 5210) - (7060 - 6710), " contributions explain $", (as * 5210 - 6710) * (top - 1), "\n")
cms <- 12 * tot26("APTC_Cnsmr_Avg_APTC"); cat("2026 average credit: CBO 7060, CMS plan selections", cms, "; implied contribution: CBO", m26, " CMS", as * 5880 - cms, " from the 2026 schedule and income mix", sum(n * cb) / sum(n), "\n")
kf <- "references/kff_marketplace_premiums/kff_average_marketplace_premiums_by_metal_tier_2018_2027.csv"; of <- "data/raw/cms_oep_2026_2026-11-25/unzipped/2026 OEP State-Level Public Use File.csv"
if (file.exists(kf) && file.exists(of)) {
  kff <- read_csv(kf, show_col_types = FALSE); o26 <- read_csv(of, show_col_types = FALSE, col_types = cols(.default = "c"), locale = locale(encoding = "latin1"), name_repair = "unique_quiet") |> rename(state = 1) |> filter(!is.na(state))
  nm <- c(state.name, "District of Columbia"); ab <- c(state.abb, "DC"); w <- sapply(ab, \(s) suppressWarnings(parse_number(o26$Cnsmr[trimws(o26$state) == s]))[1])
  fx <- sapply(2025:2027, \(y) {b <- kff$`Average Benchmark Premium`[match(paste(y, nm), paste(kff$timeframe, kff$location))]; stopifnot(!anyNA(b), !anyNA(w)); sum(b * w) / sum(w)})
  cat("fixed state weights 2025, 2026, 2027:", fx, " growth", fx[2] / fx[1] - 1, fx[3] / fx[2] - 1, "\n")
} else cat("Skipped the fixed-state-weight check: it needs KFF's state file (kff.org, Average Marketplace Premiums by Metal Tier) and the CMS 2026 state file.\n")
