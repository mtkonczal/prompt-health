# report/build_report.R: writes prompt_report.html from the saved result files, docs/methods.md and report/template.html.
#   Rscript report/build_report.R          (from the repo root; needs pandoc on the PATH or inside Quarto)
suppressPackageStartupMessages({library(data.table); library(jsonlite)})
rd <- function(f) { if (!file.exists(f)) stop("missing ", f, call. = FALSE); fread(f) }
esc <- function(x) gsub(">", "&gt;", gsub("<", "&lt;", gsub("&", "&amp;", x, fixed = TRUE), fixed = TRUE), fixed = TRUE)
n1 <- function(x, d = 1) formatC(x, format = "f", digits = d, big.mark = ",")
sg <- function(x, d = 1) paste0(ifelse(round(x, d) > 0, "+", ifelse(round(x, d) < 0, "\u2212", "")), n1(abs(x), d))
rng <- function(x, d = 1) { x <- range(x); if (sg(x[1], d) == sg(x[2], d)) sg(x[1], d) else paste(sg(x[1], d), "to", sg(x[2], d)) }
tbl <- function(head, rows, num = 2:length(head)) paste0("<div class='scroll'><table><thead><tr>", paste0("<th", ifelse(seq_along(head) %in% num, " class='n'", ""), ">", esc(head), "</th>", collapse = ""), "</tr></thead><tbody>",
  paste(vapply(rows, function(r) paste0("<tr>", paste0(ifelse(seq_along(r) == 1, "<th scope='row'>", ifelse(seq_along(r) %in% num, "<td class='n'>", "<td>")), esc(r), ifelse(seq_along(r) == 1, "</th>", "</td>"), collapse = ""), "</tr>"), ""), collapse = ""), "</tbody></table></div>")

# ---- Results ----
# Where the numbers come from, by vintage:
#   choice_model/tests/expected_answers.csv   one-year scores, current version
#   results/v041/                             ten-year paths and public options, 0.4.1
#   results/policies/                         Medicare for America and the MediKids range, 0.4.0
#   results/v0315_stage3/                     backcasts, 0.3.15
#   results/v040_corrected_checks/            silver-loading backcast, corrected December 25, 2026
# The checks below stop the build if a saved table no longer agrees with the current one-year scores.
s3 <- dcast(rd("choice_model/tests/expected_answers.csv")[measure %in% c("insured_m", "employer_m", "net_federal_b")], case ~ measure, value.var = "value")   # one-year scores, kept current by the tests
g <- rd("results/v041/generic_to_choice.csv")
g[, step := offers]; g <- g[policy %in% c("generic", "choice") & grepl("lambda 0.25", version)]
all <- rd("results/policies/all.csv"); m5 <- rd("results/policies/m4a_stage5_cases.csv"); s1 <- rd("results/policies/m4a_stage1_people.csv"); av <- rd("results/policies/m4a_stage6_avalere.csv"); sens <- rd("results/policies/m4a_stage5_sensitivity.csv")
full <- rd("results/v041/permanent_credits_2026_2036.csv")[year %between% c(2027, 2035)]; grad <- rd("results/v041/permanent_credits_gradual_2026_2036.csv")[year %between% c(2027, 2035)]
bt <- rd("results/v0315_stage3/backcast_comparison.csv"); sl <- rd("results/v040_corrected_checks/backcast_comparison.csv")   # the silver test was corrected on December 25, 2026
s <- function(id) { o <- s3[case == id]; stopifnot(nrow(o) == 1); o }; y10 <- function(p) g[policy == p & step == "y10"];
mk <- all[policy == "MediKids" & grepl("under 26", version)]
same <- function(x, id) { o <- s(id); stopifnot(nrow(x) == 1, abs(x$insured_m - o$insured_m) < 0.001, abs(x$net_federal_b - o$net_federal_b) < 0.01) }
same(rd("results/v041/permanent_credits_2026_2036.csv")[year == 2026, .(insured_m, net_federal_b = net_cy_b)], "credits_permanent")
same(mk[version == "main, under 26", .(insured_m = insured, net_federal_b)], "medikids")
P <- list(
  list(id = "Permanent enhanced credits", st = "Can be cited", ins = s("credits_permanent")$insured_m, esi = s("credits_permanent")$employer_m, net = s("credits_permanent")$net_federal_b, d = 2, emp = "Full",
       how = "Makes the 2021 to 2025 credits permanent. The credit schedule changes, premiums settle again, and employers respond.", out = sprintf("CBO: $%s billion over 2027 to 2035, against $%s billion here. Coverage is close: 3.5 million more insured in 2027, against %s million.", n1(sum(full$cbo_net_fy_b), 0), n1(sum(full$net_fy_b), 0), n1(full[year == 2027]$insured_m)), miss = sprintf("Costs about %s%% more than CBO's estimate. Higher premiums in PROMPT than in CBO's 2025 baseline explain more than half of the gap. The best lead on the rest is the tax recovered when people leave employer plans.", n1(100 * (sum(full$net_fy_b) / sum(full$cbo_net_fy_b) - 1), 0))),
  list(id = "Temporary enhanced credits", st = "Can be cited", ins = s("credits_temporary")$insured_m, esi = s("credits_temporary")$employer_m, net = s("credits_temporary")$net_federal_b, d = 2, emp = "Reduced, because the policy is temporary",
       how = "The same credits for three years. The model reduces the employer response because the extension lasts three years.", out = "CBO, for credits through 2028: employer coverage 2.1 million lower in 2028.", miss = "One-year result only on this page."),
  list(id = "Medicaid work requirements and six-month reviews", st = "Under review", ins = s("work_requirements")$insured_m, esi = s("work_requirements")$employer_m, net = s("work_requirements")$net_federal_b, d = 1, emp = "Full",
       how = "Adults who fail the model's hours or earnings test lose Medicaid, along with an equal number who qualify but lose it over paperwork. Separately, six-month reviews remove 10% of expansion enrollees.", out = "CBO: 6.0 million fewer insured, summed from its parts. This isn't an independent test, because the 10% rate comes from CBO.", miss = "The test is stricter than the law on school, household income and SNAP, so it probably overstates losses. An annual survey also misses month-to-month swings in hours."),
  list(id = "Generic public option", st = "Draft", ins = y10("generic")$insured, esi = y10("generic")$employer, net = y10("generic")$net_federal_b, d = 1, emp = "Gradual, year 10",
       how = "A public plan at each metal tier that pays hospitals 125% and doctors 110% of Medicare rates, sold on and off the exchange.", out = "RAND 2020, exchange plans only: 0.1 to 1.2 million more insured and 0.1 to 0.4 million fewer with employer coverage.", miss = "Employer losses are several times RAND's, even with offers held fixed."),
  list(id = "Affordable CHOICE Act", st = "Draft", ins = y10("choice")$insured, esi = y10("choice")$employer, net = y10("choice")$net_federal_b, d = 1, emp = "Gradual, year 10",
       how = "A public plan that pays Medicare rates and is sold only on the exchange, following S. 3599.", out = "RAND 2020: 0.1 to 1.2 million more insured and 0.1 to 0.4 million fewer with employer coverage. RAND ties credits to the public plan's price and the bill doesn't.", miss = "The savings depend more on three modeling choices than on the bill's own details."),
  list(id = "Medicare for America, under 65", st = "Draft", ins = -s1[place == "UN"]$change, esi = m5$employer_after_m - m5$employer_before_m, net = m5$net_federal_under65_b, d = 0, emp = "From no firm dropping to every firm that saves",
       how = "A public plan replaces Medicaid, CHIP and individual coverage, enrolls the uninsured, and is open to workers with job coverage. Large firms offer coverage or pay 8% of payroll, following H.R. 10924.", out = "Avalere 2019, for a similar plan in 2031: employer coverage down 21%. Ours falls 21% to 70%.", miss = "Leaves out long-term care, spending on people under 65 now on Medicare, and any cost of switching plans. Cost is before state payments."),
  list(id = "Individual mandate, full penalty", st = "Draft", ins = s("mandate")$insured_m, esi = s("mandate")$employer_m, net = s("mandate")$net_federal_b, d = 1, emp = "Full",
       how = "Brings back the 2018 penalty in 2026 dollars, as a cost of being uninsured.", out = "CBO, November 2017: ending it leaves 4 million more uninsured in the first year and 13 million by 2027. CBO later lowered that.", miss = "Premiums hardly move, though CBO expected them to be about 10% higher without a mandate."),
  list(id = "Medicare buy-in, ages 50 to 64", st = "Draft", ins = s("medicare_buyin")$insured_m, esi = s("medicare_buyin")$employer_m, net = s("medicare_buyin")$net_federal_b, d = 1, emp = "Full",
       how = "Sells traditional Medicare to people 50 to 64 in its own risk pool.", out = "RAND 2019: 0 to 1.0 million more insured. Urban 2021: 0.07 million more, at $0.1 billion.", miss = "Lacks the bill's cost-sharing help for low incomes. Supplemental coverage flips its effect on premiums."),
  list(id = "MediKids, under 26", st = "Draft", ins = s("medikids")$insured_m, esi = s("medikids")$employer_m, net = s("medikids")$net_federal_b, d = 1, emp = "None",
       how = "Opens Medicaid to everyone under 26. Sign-up rates come from published studies, not from the model.", out = "We found no outside score.", miss = sprintf("The sign-up assumption decides the result: $%s billion to $%s billion. It also counts no tax from people leaving employer plans, which would lower the middle case to about $31 billion to $32 billion.", n1(min(mk$net_federal_b), 0), n1(max(mk$net_federal_b), 0))))
P <- lapply(P, function(p) c(p[c("id", "st", "emp", "how", "out", "miss")], list(ins = rng(p$ins, p$d), esi = rng(p$esi, min(p$d, 1)), net = rng(p$net, if (grepl("MediKids|America", p$id)) 0 else 1))))
policy_table <- tbl(c("Policy", "Insured (millions)", "Employer coverage (millions)", "Net federal cost, one year ($ billions)", "Employer response", "Status"), lapply(P, function(p) c(p$id, p$ins, p$esi, p$net, p$emp, p$st)), 2:4)
policy_detail <- paste(vapply(P, function(p) sprintf("<details class='pol'><summary>%s</summary><p>%s</p><p><b>Outside estimates.</b> %s</p><p><b>Main weakness.</b> %s</p></details>", esc(p$id), esc(p$how), esc(p$out), esc(p$miss)), ""), collapse = "\n")

b <- function(c0, m) bt[case == c0 & metric == m]
back <- list(list(n = "Credits expire: whole individual market", v = b("1_expiration", "individual_market")), list(n = "Credits expire: above 400% of poverty", v = b("1_expiration", "marketplace_gt400")), list(n = "Silver loading: 250 to 300% of poverty", v = sl[case == "2_silver_from_broad" & metric == "credit_eligible_250_300"]), list(n = "Silver loading: 300 to 400% of poverty", v = sl[case == "2_silver_from_broad" & metric == "credit_eligible_300_400"]))
back <- lapply(back, function(x) list(n = x$n, lo = x$v$lower, hi = x$v$upper, ref = if (is.na(x$v$reference)) NULL else x$v$reference, model = x$v$candidate, ok = x$v$candidate >= x$v$lower && x$v$candidate <= x$v$upper))
ok <- vapply(back, `[[`, NA, "ok"); stopifnot(identical(c(ok[1:2], all(ok[3:4])), c(TRUE, FALSE, FALSE)))   # the page says one of three tests passes; the two silver rows are one test
verdict <- ifelse(ok, "Pass", "Fail"); if (!all(ok[3:4])) verdict[3:4][ok[3:4]] <- "In the band, but both groups have to pass"
back_table <- tbl(c("Episode", "Acceptance band (%)", "Model (%)", "Result"), Map(function(x, v) c(x$n, { d <- if (all(c(x$lo, x$hi) %% 1 == 0)) 0 else 1; paste(sg(x$lo, d), "to", sg(x$hi, d)) }, sg(x$model), v), back, verdict), 2:3)
ten_table <- tbl(c("Fiscal year", "Full response", "Gradual response", "CBO"), c(lapply(seq_len(nrow(full)), function(i) c(full$year[i], n1(full$net_fy_b[i]), n1(grad$net_fy_b[i]), n1(full$cbo_net_fy_b[i]))), list(c("Total", n1(sum(full$net_fy_b), 0), n1(sum(grad$net_fy_b), 0), n1(sum(full$cbo_net_fy_b), 0)))))
stepn <- c(fixed = "Offers fixed", y1 = "Year 1", y5 = "Year 5", y10 = "Year 10", full = "Full response"); setorder(g[, o := match(step, names(stepn))], policy, rho, o)
po_table <- tbl(c("CHOICE Act, insurers match a quarter", "Insured (millions)", "Employer coverage (millions)", "Net federal cost ($ billions)"), lapply(names(stepn), function(k) { r <- g[policy == "choice" & rho == 0.25 & step == k]; c(stepn[[k]], sg(r$insured), sg(r$employer), sg(r$net_federal_b)) }))
m4_table <- tbl(c("Case", "Employer coverage after (millions)", "On the public plan, not counting people already on Medicare (millions)", "Net new federal cost ($ billions)"), lapply(seq_len(nrow(m5)), function(i) c(paste0(m5$preference[i], ": ", tolower(substr(m5$employers[i], 1, 1)), substring(m5$employers[i], 2)), n1(m5$employer_after_m[i], 0), n1(m5$public_m[i], 0), n1(m5$net_federal_under65_b[i], 0))))
stopifnot(length(P) == 9, nrow(full) == 9, nrow(m5) == 8, nrow(g) >= 19)

# ---- Methods: every section of docs/methods.md, folded ----
pd <- Sys.which("pandoc"); if (!nzchar(pd)) { q <- Sys.glob("/Applications/quarto/bin/tools/*/pandoc"); q <- c(q, Sys.glob("/Applications/quarto/bin/tools/pandoc")); if (length(q)) pd <- q[1] else stop("pandoc not found", call. = FALSE) }
tf <- tempfile(fileext = ".html"); if (system2(pd, c("-f", "markdown+tex_math_dollars-implicit_figures+lists_without_preceding_blankline", "-t", "html5", "--mathml", "--wrap=none", "-o", tf, "docs/methods.md")) != 0) stop("pandoc failed", call. = FALSE)
h <- paste(readLines(tf, encoding = "UTF-8"), collapse = "\n"); h <- sub("^[\\s\\S]*?</h1>", "", h, perl = TRUE); h <- gsub("<hr ?/?>", "", h); h <- gsub("href=\"(?!https?:|#)([^\"]+)\"", "href=\"docs/\\1\"", h, perl = TRUE); h <- gsub("href=\"docs/../", "href=\"", h, fixed = TRUE); h <- gsub("<table", "<div class='scroll'><table", h, fixed = TRUE); h <- gsub("</table>", "</table></div>", h, fixed = TRUE); h <- gsub(" style=\"[^\"]*text-align: right;?\"", " class=\"n\"", h)
h <- gsub("<h2 id=\"([^\"]+)\">(.*?)</h2>", "\u0001\\1\u0002\\2\u0003", h, perl = TRUE); part <- strsplit(h, "\u0001", fixed = TRUE)[[1]]
methods <- paste0(part[1], paste(vapply(part[-1], function(x) { id <- sub("\u0002[\\s\\S]*", "", x, perl = TRUE); ti <- sub("^[\\s\\S]*?\u0002([\\s\\S]*?)\u0003[\\s\\S]*$", "\\1", x, perl = TRUE); sprintf("<details class='meth' id='%s'><summary>%s</summary>\n%s</details>", id, ti, sub("^[\\s\\S]*?\u0003", "", x, perl = TRUE)) }, ""), collapse = "\n"))
stopifnot(length(part) == 15)                                                    # intro and 14 sections

data <- list(ten = list(year = full$year, net = list(full = full$net_fy_b, gradual = grad$net_fy_b, cbo = full$cbo_net_fy_b), insured = list(full = full$insured_m, gradual = grad$insured_m, cbo = full$cbo_insured_m)), back = back,
  po = lapply(split(g, by = c("policy", "rho")), function(x) list(policy = x$policy[1], rho = x$rho[1], step = unname(stepn[x$step]), insured = x$insured, employer = x$employer, net = x$net_federal_b)) |> unname(),
  m4a = m5[, .(preference, employers, before = employer_before_m, after = employer_after_m, public = public_m, plan = plan_b, premium = premium_b, contributions = contributions_b, excess = excess_b, charge = charge_b - charge_65_b, tax = tax_b - tax_65_b, ended = ended_b, net = net_federal_under65_b)])
t <- paste(readLines("report/template.html", encoding = "UTF-8"), collapse = "\n")
fill <- list(POLICY_TABLE = policy_table, POLICY_DETAIL = policy_detail, TEN_TABLE = ten_table, BACK_TABLE = back_table, PO_TABLE = po_table, M4A_TABLE = m4_table, METHODS = methods, DATA = gsub("</", "<\\/", toJSON(data, auto_unbox = TRUE, digits = 6, null = "null"), fixed = TRUE),
  TEN_FULL = n1(sum(full$net_fy_b), 0), TEN_GRAD = n1(sum(grad$net_fy_b), 0), TEN_CBO = n1(sum(full$cbo_net_fy_b), 0), M4A_LO = n1(min(m5$net_federal_under65_b), 0), M4A_HI = n1(max(m5$net_federal_under65_b), 0), SENS_LO = n1(min(sens$net_federal_under65_b), 0), SENS_HI = n1(max(sens$net_federal_under65_b), 0), ESI_BEFORE = n1(m5$employer_before_m[1], 0), ESI_HI = n1(max(m5$employer_after_m), 0), ESI_LO = n1(min(m5$employer_after_m), 0))
for (n in names(fill)) { key <- paste0("{{", n, "}}"); if (!grepl(key, t, fixed = TRUE)) stop("template lacks ", key, call. = FALSE); t <- paste(strsplit(paste0(t, " "), key, fixed = TRUE)[[1]], collapse = fill[[n]]) }
if (grepl("\\{\\{[A-Z_0-9]+\\}\\}", t)) stop("unfilled slot in the template", call. = FALSE)
writeLines(sub(" $", "", t), "prompt_report.html", useBytes = TRUE); cat(sprintf("prompt_report.html: %.0f KB\n", file.size("prompt_report.html") / 1024))
