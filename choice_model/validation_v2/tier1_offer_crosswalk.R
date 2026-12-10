# Fractional membership in the employer study's size strata. SUSB employment
# weights split only model bins crossed by a study cutoff.
tier1_offer_crosswalk <- function(susb_path) {
  census <- data.table::fread(susb_path, select = c("STATE", "NAICS", "ENTRSIZE", "EMPL"))
  census <- census[STATE == 0 & NAICS == "--"]
  partial_bins <- c(7:12, 13:19)
  counts <- census[ENTRSIZE %in% partial_bins]
  stopifnot(setequal(counts$ENTRSIZE, partial_bins), !anyDuplicated(counts$ENTRSIZE),
            all(is.finite(counts$EMPL)), all(counts$EMPL > 0))
  share_25_49 <- counts[ENTRSIZE %in% 7:10, sum(EMPL)] / counts[ENTRSIZE %in% 7:12, sum(EMPL)]
  share_500_999 <- counts[ENTRSIZE %in% 18:19, sum(EMPL)] / counts[ENTRSIZE %in% 13:19, sum(EMPL)]
  rbind(
    lt25 = c(offer_0_49 = 1, offer_50_499 = 0, offer_500_plus = 0),
    s25_99 = c(share_25_49, 1 - share_25_49, 0),
    s100_999 = c(0, 1 - share_500_999, share_500_999),
    s1000p = c(0, 0, 1)
  )
}

# The paper weights offering by employees in the private sector. The
# elasticity denominator is baseline expected offers in each study bin.
tier1_offer_elasticities <- function(workers, baseline, scenario, crosswalk, price_change = 0.1) {
  stopifnot(length(baseline) == nrow(workers), length(scenario) == nrow(workers),
            is.logical(workers$private), length(workers$private) == nrow(workers),
            !anyNA(workers$private), length(price_change) == 1L,
            is.finite(price_change), price_change != 0)
  keep <- workers$private
  index <- match(workers$size[keep], rownames(crosswalk))
  weight <- workers$wgt[keep]
  base <- baseline[keep]
  scen <- scenario[keep]
  stopifnot(!anyNA(index), all(is.finite(weight) & weight > 0),
            all(is.finite(base) & base >= 0 & base <= 1),
            all(is.finite(scen) & scen >= 0 & scen <= 1))
  membership <- crosswalk[index, , drop = FALSE]
  initial_offers <- colSums(membership * (weight * base))
  stopifnot(all(initial_offers > 0))
  colSums(membership * (weight * (scen - base))) / initial_offers / price_change
}
