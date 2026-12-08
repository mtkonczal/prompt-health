# =============================================================================
# po_diagnostics.R: EXPLORATORY diagnostics for the public-option build (rulings 9a, 9b). Not a reported score.
#   (a) Issuers per rating area from the HIOS issuer ID (first 5 characters of PlanId, rate PUF used by exchange_puf_2026.R).
#   (b) Base silver CSR load and the CSR share of silver enrollees (d72 base evaluation).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 Rscript choice_model/analysis/po_diagnostics.R
# Output: choice_model/output/po_diagnostics_exploratory.txt (gitignored)
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
out <- file.path(root, "choice_model/output/po_diagnostics_exploratory.txt"); sink(out, split = TRUE)
cat("EXPLORATORY: public-option diagnostics, d72\n")
# ---- (a) issuers per rating area (same plan filter as exchange_puf_2026.R, silver and all metals) ----
pdir <- Sys.glob(file.path(root, "data/raw/cms_exchange_puf_py2026_*/unzipped"))[1]
pa <- fread(file.path(pdir, "plan-attributes-puf.csv"), encoding = "UTF-8")
setnames(pa, sub("^﻿", "", names(pa)))
pa <- pa[MarketCoverage == "Individual" & DentalOnlyPlan == "No" & ChildOnlyOffering != "Allows Child-Only" & MetalLevel %in% c("Bronze", "Expanded Bronze", "Silver", "Gold")]
pa[, `:=`(scid = substr(PlanId, 1, 14), metal = substr(sub("Expanded ", "", MetalLevel), 1, 1))]
on_ex <- pa[grepl("On Exchange Plan$", CSRVariationType), unique(scid)]
pa <- unique(pa[scid %in% on_ex, .(scid, metal)])
r <- fread(file.path(pdir, "rate-puf.csv"), select = c("StateCode", "PlanId", "RatingAreaId", "Age", "IndividualRate"))
r <- r[Age == "21" & IndividualRate > 0 & IndividualRate < 9999]
r <- merge(r, pa, by.x = "PlanId", by.y = "scid"); r[, issuer := substr(PlanId, 1, 5)]
ra <- r[, .(n_issuers = uniqueN(issuer), n_sil_issuers = uniqueN(issuer[metal == "S"]), n_sil_plans = sum(metal == "S")), by = .(StateCode, RatingAreaId)]
cat(sprintf("rating areas %d (HealthCare.gov states %d)\n", nrow(ra), uniqueN(ra$StateCode)))
for (v in c("n_issuers", "n_sil_issuers")) {
  x <- ra[[v]]; cat(sprintf("%s: mean %.2f sd %.2f median %g p10 %g p90 %g; share <=2: %.3f; share ==1: %.3f\n", v, mean(x), sd(x), median(x), quantile(x, .1), quantile(x, .9), mean(x <= 2), mean(x == 1)))
}
cat("issuer-count distribution (all metals):\n"); print(ra[, .N, by = n_issuers][order(n_issuers)])
cat("s0 = 1/(I+1): mean", round(mean(1 / (ra$n_issuers + 1)), 4), " 1/(mean I+1):", round(1 / (mean(ra$n_issuers) + 1), 4), "\n")
st <- ra[, .(mean_I = mean(n_issuers), min_I = min(n_issuers), n = .N), by = StateCode][order(mean_I)]
cat("state mean issuers per area (lowest 8, highest 4):\n"); print(rbind(head(st, 8), tail(st, 4)))
fwrite(ra, file.path(root, "choice_model/output/po_issuers_by_rating_area_exploratory.csv"))
# ---- (b) base CSR load and CSR share of silver enrollees ----
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prm <- cm_params(); cl <- applicable_pct_schedules()$current_law_2026
bc <- calibrate_baseline(readRDS(cm_base_file(root)), prm, cl)
be <- bc$base_eval; S <- bc$S; F <- bc$F
cat(sprintf("\nbase silver CSR load L0 = %.4f; Rstd0 = %.4f; R0 = %.4f\n", bc$b0$L, bc$b0$Rstd, bc$R0))
sw <- S$d$wgt; fw <- F$fam$hiu$W / F$fam$hiu$n_mod
s_sil <- sw * be$sP[, "mS"]; f_sil <- fw * be$fP[, "mS"]
s_csr <- sum(s_sil[be$sp$csr != "S"]); f_csr <- sum(f_sil[be$fp$csr != "S"])
tot <- sum(s_sil) + sum(f_sil)
cat(sprintf("on-exchange silver enrollment (HIU-weighted units): singles %.2fM, families %.2fM (family units are HIUs times avg member weight)\n", sum(s_sil) / 1e6, sum(f_sil) / 1e6))
cat(sprintf("CSR-variant share of on-exchange silver enrollment (mS only): %.3f\n", (s_csr + f_csr) / tot))
sil_all <- c("mS", "oS")
s_all <- sw * rowSums(be$sP[, sil_all]); f_all <- fw * rowSums(be$fP[, c("mS", "oS", "SM1S", "SM2S")])
cat(sprintf("silver incl. off-exchange: CSR-variant share (on-exchange CSR enrollees over all silver) %.3f\n", (s_csr + f_csr) / (sum(s_all) + sum(f_all))))
sink()
