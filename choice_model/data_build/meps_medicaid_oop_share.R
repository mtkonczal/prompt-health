# Reproducible extraction of Medicaid OOP / total expenditure share from AHRQ MEPS-HC 2023-2024.
# Source files on disk: data/raw/meps/h251_2026-11-24/h251.dta (2023) and h256_2026-11-24/h256.dta (2024).
# Primary definition: pooled 2023-2024 person-weighted aggregate sum(PERWT * TOTSLF) / sum(PERWT * TOTEXP)
# among full-year (all 12 edited monthly indicators MCDJA..MCDDE == 1) Medicaid-only enrollees aged 0-64
# with no private coverage (PRVEV != 1), no Medicare (MCREV != 1), and PERWT > 0.
# Usage: OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/data_build/meps_medicaid_oop_share.R
library(data.table)
library(haven)
setDTthreads(1L)

months <- c("JA", "FE", "MA", "AP", "MY", "JU", "JL", "AU", "SE", "OC", "NO", "DE")
specs <- list(
  list(yr = 2023L, yy = "23", path = "data/raw/meps/h251_2026-11-24/h251.dta"),
  list(yr = 2024L, yy = "24", path = "data/raw/meps/h256_2026-11-24/h256.dta")
)

rows <- list()
for (sp in specs) {
  yy <- sp$yy
  mcd_m <- paste0("MCD", months, yy, "X")
  wt <- paste0("PERWT", yy, "F")
  tot <- paste0("TOTEXP", yy)
  slf <- paste0("TOTSLF", yy)
  mcd_exp <- paste0("TOTMCD", yy)
  age <- paste0("AGE", yy, "X")
  prv <- paste0("PRVEV", yy)
  mcr <- paste0("MCREV", yy)
  want <- c(wt, tot, slf, mcd_exp, age, prv, mcr, mcd_m)
  df <- as.data.table(haven::read_dta(sp$path, col_select = tidyselect::any_of(c(want, tolower(want)))))
  setnames(df, toupper(names(df)))
  stopifnot(all(want %in% names(df)))
  fy_mcd <- rowSums(df[, lapply(.SD, function(x) as.integer(x) == 1L), .SDcols = mcd_m]) == 12L
  base_ok <- df[[age]] >= 0 & df[[age]] < 65 & fy_mcd & df[[prv]] != 1 & df[[mcr]] != 1 & df[[wt]] > 0
  for (grp in c("all_u65", "adults_19_64", "children_0_18")) {
    msk <- base_ok & switch(grp,
      all_u65 = TRUE,
      adults_19_64 = df[[age]] >= 19,
      children_0_18 = df[[age]] <= 18
    )
    sub <- df[msk]
    rows[[length(rows) + 1L]] <- data.table(
      year = as.character(sp$yr), group = grp, n = nrow(sub),
      wgt_m = sum(sub[[wt]]) / 1e6,
      oop_sum = sum(sub[[wt]] * sub[[slf]]),
      tot_sum = sum(sub[[wt]] * sub[[tot]]),
      oop_mcd_sum = sum(sub[[wt]] * (sub[[slf]] + sub[[mcd_exp]]))
    )
  }
}
dt <- rbindlist(rows)
pooled <- dt[, .(year = "2023-2024", n = sum(n), wgt_m = mean(wgt_m),
                 oop_sum = sum(oop_sum), tot_sum = sum(tot_sum), oop_mcd_sum = sum(oop_mcd_sum)), by = group]
out <- rbind(dt, pooled)
out[, `:=`(oop_share_tot = oop_sum / tot_sum, oop_share_oop_mcd = oop_sum / oop_mcd_sum)]
out[, c("oop_sum", "tot_sum", "oop_mcd_sum") := NULL]
print(out, digits = 6)
fwrite(out, "choice_model/data/meps_2023_2024_medicaid_oop_share.csv")
cat("Wrote choice_model/data/meps_2023_2024_medicaid_oop_share.csv\n")
