# Create the Phase 2 person file with one seeded rating area per HIU.
library(data.table)
setDTthreads(1)
args <- commandArgs(TRUE)
base <- if (length(args)) args[1] else "data/processed/base_file/asec2026_persons_v6.rds"
out <- if (length(args) >= 2L) args[2] else "data/processed/base_file/asec2026_persons_v6_areas.rds"
puf <- "data/raw/cms_exchange_puf_py2026_2026-11-25/unzipped"
ra <- fread("choice_model/data/exchange_py2026_rating_areas.csv")
wt <- fread("data/raw/cms_rating_areas_2026-12-09/area_weights.csv")
state <- fread("choice_model/data/exchange_py2026_state_po_inputs.csv", select = c("state", "GESTFIPS"))
stopifnot(!anyDuplicated(wt, by = c("state", "rating_area")), nrow(wt) == nrow(ra))
ra <- merge(ra, wt, by = c("state", "rating_area"), all.x = TRUE)
stopifnot(!anyNA(ra$selections))
pa <- fread(file.path(puf, "plan-attributes-puf.csv"),
            select = c("PlanId", "MarketCoverage", "DentalOnlyPlan", "ChildOnlyOffering", "MetalLevel", "CSRVariationType"))
on <- pa[MarketCoverage == "Individual" & DentalOnlyPlan == "No" & ChildOnlyOffering != "Allows Child-Only" &
           MetalLevel %in% c("Bronze", "Expanded Bronze", "Silver", "Gold") &
           grepl("On Exchange Plan$", CSRVariationType), unique(substr(PlanId, 1, 14))]
r <- fread(file.path(puf, "rate-puf.csv"), select = c("StateCode", "IssuerId", "PlanId", "RatingAreaId", "Age", "IndividualRate"))
issuers <- r[Age == "21" & IndividualRate > 0 & IndividualRate < 9999 & PlanId %chin% on,
             .(I_ra = uniqueN(IssuerId)), by = .(state = StateCode, rating_area = RatingAreaId)]
ra <- merge(ra, issuers, by = c("state", "rating_area"), all.x = TRUE)
ra <- merge(ra, state, by = "state")
stopifnot(!anyNA(ra$I_ra), all(ra[, sum(selections), by = state]$V1 > 0),
          all(is.finite(ra[selections > 0, S_2nd])), all(is.finite(ra[selections > 0, ratio_Smin])))
setorder(ra, GESTFIPS, rating_area)
p <- readRDS(base)
hu <- unique(p[, .(hiu_id, GESTFIPS)])
stopifnot(!anyDuplicated(hu$hiu_id))
setorder(hu, hiu_id)
set.seed(20261209)
hu[, draw := runif(.N)]
areas <- split(seq_len(nrow(ra)), ra$GESTFIPS)
hu[, choice := {
  k <- areas[[as.character(GESTFIPS[1L])]]
  if (is.null(k)) rep(NA_integer_, .N)
  else k[pmin(findInterval(draw, cumsum(ra$selections[k]) / sum(ra$selections[k])) + 1L, length(k))]
}, by = GESTFIPS]
hu[, `:=`(RatingAreaId = ra$rating_area[choice],
          ra_bench21 = ra$S_2nd[choice] * 12, ra_s_min = ra$S_min[choice] * 12,
          ra_ratio_b = ra$ratio_B[choice], ra_ratio_s = ra$ratio_Smin[choice],
          ra_ratio_g = ra$ratio_G[choice], ra_issuers = ra$I_ra[choice])]
p[hu, on = .(hiu_id), `:=`(RatingAreaId = i.RatingAreaId, ra_bench21 = i.ra_bench21,
                           ra_s_min = i.ra_s_min, ra_ratio_b = i.ra_ratio_b, ra_ratio_s = i.ra_ratio_s,
                           ra_ratio_g = i.ra_ratio_g, ra_issuers = i.ra_issuers)]
stopifnot(all(is.finite(p$ra_bench21[!is.na(p$RatingAreaId)])),
          all(!is.na(p$RatingAreaId[p$GESTFIPS %in% ra$GESTFIPS])),
          all(is.na(p$RatingAreaId[!p$GESTFIPS %in% ra$GESTFIPS])))
tmp <- tempfile("rating-areas-", dirname(out), fileext = ".rds")
saveRDS(p, tmp)
stopifnot(file.rename(tmp, out))
cat(sprintf("Assigned PY2026 rating areas to %d HIUs in %d states\n",
            hu[!is.na(RatingAreaId), .N], uniqueN(ra$GESTFIPS)))
