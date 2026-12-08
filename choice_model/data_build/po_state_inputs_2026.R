# =============================================================================
# po_state_inputs_2026.R
# State-level inputs for the public-option module (R/28_public_option.R): issuers per rating area (HIOS issuer id = first 5
# characters of PlanId in the rate PUF) and the lowest-to-second-lowest silver ratio. Same plan filter as exchange_puf_2026.R.
#   Rscript choice_model/data_build/po_state_inputs_2026.R
# Output (committed): choice_model/data/exchange_py2026_state_po_inputs.csv (51 rows)
#   mean_issuers : unweighted mean over the state's rating areas
#   s0           : unweighted mean over rating areas of 1/(I + 1), the public plan's equal-price share among I private issuers + itself
#   ratio_Smin   : copied from exchange_py2026_state_tiers.csv (unweighted mean over rating areas of S_min / S_2nd)
#   share_le2    : share of the state's rating areas with <= 2 issuers (exit-bound sensitivity)
# LIMITATIONS: no enrollment weights per rating area exist (no county crosswalk), so state means are unweighted. The 21
# state-based-marketplace states are not in the PUF; they take the HealthCare.gov means weighted by 2026 OEP plan selections
# (as exchange_puf_2026.R does for tier ratios). Imputed, flagged by source.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
pdir <- Sys.glob(file.path(root, "data/raw/cms_exchange_puf_py2026_*/unzipped"))[1]
pa <- fread(file.path(pdir, "plan-attributes-puf.csv"), encoding = "UTF-8")
setnames(pa, sub("^﻿", "", names(pa)))
pa <- pa[MarketCoverage == "Individual" & DentalOnlyPlan == "No" & ChildOnlyOffering != "Allows Child-Only" & MetalLevel %in% c("Bronze", "Expanded Bronze", "Silver", "Gold")]
pa[, scid := substr(PlanId, 1, 14)]
on_ex <- pa[grepl("On Exchange Plan$", CSRVariationType), unique(scid)]
pa <- unique(pa[scid %in% on_ex, .(scid)])
r <- fread(file.path(pdir, "rate-puf.csv"), select = c("StateCode", "PlanId", "RatingAreaId", "Age", "IndividualRate"))
r <- r[Age == "21" & IndividualRate > 0 & IndividualRate < 9999]
r <- merge(r, pa, by.x = "PlanId", by.y = "scid"); r[, issuer := substr(PlanId, 1, 5)]
ra <- r[, .(I = uniqueN(issuer)), by = .(state = StateCode, RatingAreaId)]
st <- ra[, .(n_rating_areas = .N, mean_issuers = mean(I), s0 = mean(1 / (I + 1)), share_le2 = mean(I <= 2)), by = state]
tiers <- fread(file.path(root, "choice_model/data/exchange_py2026_state_tiers.csv"))
out <- merge(tiers[, .(state, GESTFIPS, ratio_Smin, cms_selections, tier_source = source)], st, by = "state", all.x = TRUE)
hc <- out[!is.na(s0)]
for (v in c("mean_issuers", "s0", "share_le2")) out[is.na(get(v)), (v) := hc[, weighted.mean(get(v), cms_selections)]]
out[, source := fifelse(is.na(n_rating_areas), "HealthCare.gov weighted mean (state-based exchange, not in PUF)", "Exchange PUF PY2026")]
setorder(out, GESTFIPS)
stopifnot(nrow(out) == 51, !anyNA(out$s0), !anyNA(out$ratio_Smin))
fwrite(out[, .(state, GESTFIPS, ratio_Smin, mean_issuers, s0, share_le2, n_rating_areas, source)], file.path(root, "choice_model/data/exchange_py2026_state_po_inputs.csv"))
cat(sprintf("wrote 51 rows; s0 range %.3f-%.3f; ratio_Smin range %.3f-%.3f\n", min(out$s0), max(out$s0), min(out$ratio_Smin), max(out$ratio_Smin)))
