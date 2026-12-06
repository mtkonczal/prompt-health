# MediKids Stage 2 COUNTS: weighted persons aged 19-25 in the base person file. Counts only; no model, no calibration, no score.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p5_medikids_stage2_counts.R
# Scoping: choice_model/output/p5_medikids_stage2_scoping.md. Weights are p$wgt (persons), reported in millions.
data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
bf <- list.files("data/processed/base_file", pattern = "^asec2026_persons_v4[.]rds$", full.names = TRUE); stopifnot(length(bf) == 1L)
cat("person file:", bf, "\n"); p <- data.table::as.data.table(readRDS(bf))
need <- c("A_AGE", "wgt", "hiu_size", "nondep_child", "parent_hiu_id", "spouse_pid", "cov_medicare_adj", "cov_other_adj", "cov_esi_adj", "cov_esi_out", "cov_medicaid_adj",
          "cov_marketplace_adj", "cov_nongroup_adj", "cov_offmarket_adj", "NOW_OWNGRP", "pe_medicaid_category", "medicaid_chip_elig_rules", "medicaid_chip_elig_hisim", "pe_immigration_status")
miss <- setdiff(need, names(p)); if (length(miss)) stop("missing columns: ", paste(miss, collapse = ", "))
cat("total persons (M), all ages:", round(sum(p$wgt) / 1e6, 2), "\n")
y <- p[!is.na(A_AGE) & A_AGE >= 19 & A_AGE <= 25]
hc <- p5_held_constant(p)[!is.na(p$A_AGE) & p$A_AGE >= 19 & p$A_AGE <= 25]
M <- function(i) round(sum(y$wgt[i]) / 1e6, 3)
cat(sprintf("\nAges 19-25: %d rows, %.3fM persons; nondep_child (flag) %.3fM\n", nrow(y), sum(y$wgt) / 1e6, M(y$nondep_child %in% TRUE)))
tab <- function(lbl, f) { f <- factor(f); t <- vapply(levels(f), function(l) M(f == l & !is.na(f)), numeric(1)); d <- data.frame(group = c(levels(f), "TOTAL"), persons_M = c(t, sum(t)))
  cat("\n", lbl, "\n", sep = ""); print(d, row.names = FALSE); invisible(d) }

# (a) role
role <- ifelse(y$nondep_child %in% TRUE & y$hiu_size == 1, "1 nondependent, own single HIU (parent_hiu_id set)",
        ifelse(y$nondep_child %in% TRUE, "2 nondependent, in a multiperson HIU (has own spouse/child? hiu_size>1)",
        ifelse(y$hiu_size == 1, "3 other single HIU", "4 family-pass member (hiu_size >= 2, not nondependent)")))
tab("(a) HIU role", role)
# held constant, with the model's rule (p5_held_constant) and a reason (first match in this order)
sing <- y$hiu_size == 1
reason <- ifelse(!hc, "modeled",
  ifelse(y$cov_medicare_adj %in% 1, "held: Medicare",
  ifelse(y$cov_other_adj %in% 1, "held: other coverage (military/VA/IHS/student/foreign)",
  ifelse(sing & y$cov_esi_adj %in% 1 & !(y$NOW_OWNGRP %in% 1), "held: ESI as non-policyholder (singles rule)",
  ifelse(y$cov_esi_adj %in% 1 & y$cov_medicaid_adj %in% 1, "held: ESI + Medicaid",
  ifelse(y$pe_medicaid_category %in% disability_medicaid_categories, "held: disability Medicaid",
  ifelse(!sing & y$cov_esi_out %in% 1, "held: ESI from outside the home (family rule)", "held: other"))))))) 
tab("(a2) modeled vs held constant, by reason", reason)
cat("\n(a3) role x held constant (persons, M)\n"); print(round(xtabs(y$wgt ~ role + ifelse(hc, "held", "modeled")) / 1e6, 3))

# (b) coverage, mutually exclusive in this priority (adjusted base-file flags)
cov <- ifelse(y$cov_medicare_adj %in% 1, "Medicare", ifelse(y$cov_other_adj %in% 1, "Other (military/VA/other)",
  ifelse(y$cov_esi_adj %in% 1 & y$NOW_OWNGRP %in% 1, "ESI policyholder",
  ifelse(y$cov_esi_adj %in% 1 & y$nondep_child %in% TRUE, "ESI non-policyholder, nondependent (a parent's plan)",
  ifelse(y$cov_esi_adj %in% 1, "ESI non-policyholder, other (spouse's plan etc.)",
  ifelse(y$cov_medicaid_adj %in% 1, "Medicaid/CHIP",
  ifelse(y$cov_marketplace_adj %in% 1, "Marketplace",
  ifelse(y$cov_nongroup_adj %in% 1 | y$cov_offmarket_adj %in% 1, "Off-marketplace nongroup", "Uninsured"))))))))
tab("(b) coverage (priority order: Medicare, other, ESI policyholder, ESI non-policyholder (nondep / other), Medicaid, marketplace, off-marketplace, uninsured)", cov)
cat(sprintf("\n(b2) overlap: ESI and Medicaid both flagged %.3fM (among them nondependents %.3fM)\n", M(y$cov_esi_adj %in% 1 & y$cov_medicaid_adj %in% 1), M(y$cov_esi_adj %in% 1 & y$cov_medicaid_adj %in% 1 & y$nondep_child %in% TRUE)))
cat("\n(b3) role x coverage (persons, M)\n"); print(round(xtabs(y$wgt ~ role + cov) / 1e6, 3))

# (c) already Medicaid eligible
el <- ifelse(y$medicaid_chip_elig_rules %in% TRUE, "eligible by rules", ifelse(y$medicaid_chip_elig_hisim %in% TRUE, "eligible only by HISIM reporters rule", "not eligible"))
tab("(c) Medicaid/CHIP eligibility (as the kids switch defines: rules, then hisim)", el)
cat("\n(c2) role x eligibility (persons, M)\n"); print(round(xtabs(y$wgt ~ role + el) / 1e6, 3))
cat("\n(c3) coverage x eligibility (persons, M)\n"); print(round(xtabs(y$wgt ~ cov + el) / 1e6, 3))

# (d) immigration status (PolicyEngine)
im <- as.character(y$pe_immigration_status); im[is.na(im)] <- "NA"
tab("(d) immigration status (pe_immigration_status)", im)
cat("\n(d2) not-eligible persons by immigration status (M)\n"); print(round(xtabs(y$wgt[el == "not eligible"] ~ im[el == "not eligible"]) / 1e6, 3))

# (e) what the cheap partial (modeled singles 19-25) covers vs leaves out
cover <- sing & !hc
part <- ifelse(cover, "COVERED: modeled singles 19-25", ifelse(sing & hc, "LEFT OUT: held-constant singles", ifelse(y$nondep_child %in% TRUE, "LEFT OUT: nondependent in a multiperson HIU", "LEFT OUT: other family-pass members")))
tab("(e) cheap partial score coverage", part)
cat("\n(e2) COVERED vs LEFT OUT among those NOT already Medicaid-eligible (newly eligible under an age-25 rule, before any exclusions), M\n")
ne <- el == "not eligible"; print(round(tapply(y$wgt[ne], part[ne], sum) / 1e6, 3))
cat("\n(e3) held-constant singles: coverage of the left-out group (M)\n"); k <- sing & hc; print(round(tapply(y$wgt[k], cov[k], sum) / 1e6, 3))

# ---- (f) Added 2026-11-30: parent-HIU link, offer and ESI policyholder, for nondependents on a parent's plan and for the uninsured not-yet-eligible ----
# Parent HIU = hiu_id == parent_hiu_id (03_hiu.R:83-89). Heads = hiu_member_type 1 or 2. "Offer" = NOW_OWNGRP == 1 | ESICOULD == 1 (as build_families, 07_family_data.R). Policyholder = cov_esi_adj == 1 & NOW_OWNGRP == 1.
if (!"ESICOULD" %in% names(p)) stop("ESICOULD missing")
hd <- p[hiu_member_type %in% 1:2, .(par_policyholder = any(cov_esi_adj %in% 1 & NOW_OWNGRP %in% 1), par_offer = any(NOW_OWNGRP %in% 1 | ESICOULD %in% 1),
                                     par_any_esi = any(cov_esi_adj %in% 1)), by = hiu_id]
yy <- merge(data.table::copy(y)[, `:=`(.r = .I, cov = cov, el = el, role = role)], hd, by.x = "parent_hiu_id", by.y = "hiu_id", all.x = TRUE, sort = FALSE)
data.table::setorder(yy, .r)
yy[, link := ifelse(is.na(parent_hiu_id), "no parent HIU linked", ifelse(is.na(par_offer), "parent HIU id not found among heads", "parent HIU linked"))]
yy[, par := ifelse(link != "parent HIU linked", link, ifelse(par_policyholder, "parent ESI policyholder", ifelse(par_offer, "parent has an offer (no ESI)", ifelse(par_any_esi, "parent HIU has ESI member, no head policyholder/offer", "no parent offer, no ESI policyholder"))))]
cat("\n(f1) 19-25 with ESI as non-policyholder, split nondependent (parent plan label) vs other: total persons (M)\n")
q <- yy[grepl("^ESI non-policyholder", cov), .(M = round(sum(wgt) / 1e6, 3)), by = .(cov)]; print(q)
g <- function(lbl, sel) { cat("\n", lbl, ": ", round(sum(yy$wgt[sel]) / 1e6, 3), "M\n", sep = ""); d <- yy[sel, .(persons_M = round(sum(wgt) / 1e6, 3), rows = .N), by = par]; print(d[order(-persons_M)]) }
g("(f2) nondependents on a parent's plan (cov label 'ESI non-policyholder, nondependent')", yy$cov == "ESI non-policyholder, nondependent (a parent's plan)")
g("(f3) ESI non-policyholder, OTHER (no nondependent flag)", yy$cov == "ESI non-policyholder, other (spouse's plan etc.)")
g("(f4) uninsured and not Medicaid-eligible (the 3.59M)", yy$cov == "Uninsured" & yy$el == "not eligible")
g("(f5) uninsured not eligible AND nondependent flag", yy$cov == "Uninsured" & yy$el == "not eligible" & yy$nondep_child %in% TRUE)
cat("\n(f6) the 8.05M: parent HIU has the SAME-person-coverage check: parent policyholder or offer (M)", round(sum(yy$wgt[yy$cov == "ESI non-policyholder, nondependent (a parent's plan)" & (yy$par_policyholder %in% TRUE | yy$par_offer %in% TRUE)]) / 1e6, 3), "\n")
cat("\nDONE (counts only)\n")
