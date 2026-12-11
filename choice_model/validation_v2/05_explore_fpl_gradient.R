# EXPLORATORY (D74): not preregistered; never used to change parameters.
# Question: does the 2025->2026 expiration miss share one shape across income in v0.2 and v0.1.10?
# Stop rule: modeled and observed Marketplace change by FPL band for both models, and which of three
# hypotheses (static overshoot everywhere, wrong income gradient, $0-premium cliff) the pattern supports.
#
# Inputs: per-person Backcast 1 mass written by 02_backcast_real_world.R --person-level (v0.2 locked)
# and 03_v0110_comparison.R b1 (v0.1.10 d72), both on asec2025_persons_v6.rds; CMS OEP state-level
# PUFs 2025 and 2026, national "All" row. OEP counts plan selections, not paid enrollment, so it misses
# non-payment after auto-renewal, which the KFF June effectuated figure (-18%) includes.
# Usage: Rscript choice_model/validation_v2/05_explore_fpl_gradient.R <v02_person_level.csv> <v0110_person_level.csv> <out.csv>
library(data.table)
setDTthreads(1L)
args <- commandArgs(TRUE)
stopifnot(length(args) == 3L, file.exists(args[1:2]), !file.exists(args[3]))

num <- function(x) as.numeric(gsub("[,*$ ]", "", x))
oep <- rbindlist(lapply(2025:2026, function(y) {
  d <- fread(sprintf("data/raw/cms_oep_%d_2026-11-25/unzipped/%d OEP State-Level Public Use File.csv", y, y),
             colClasses = "character", header = TRUE, check.names = TRUE, fill = TRUE)
  d <- d[Pltfrm == "All"]
  stopifnot(nrow(d) == 1L)
  bands <- c(lt100 = "FPL_LT100", `100_150` = "FPL_100_150", `150_200` = "FPL_150_200", `200_250` = "FPL_200_250",
             `250_300` = "FPL_250_300", `300_400` = "FPL_300_400", `400_500` = "FPL_400_500", gt500 = "FPL_GT500",
             unknown = "FPL_OTHR")
  v <- vapply(bands, function(b) num(d[[b]]), 0)
  # The nine non-overlapping bands must reproduce total consumers.
  stopifnot(isTRUE(all.equal(sum(v), num(d$Cnsmr))))
  data.table(year = y, band = names(bands), n = v)
}))
oep <- dcast(oep, band ~ year, value.var = "n")
setnames(oep, c("2025", "2026"), c("oep_2025", "oep_2026"))

band_of <- function(f) fcase(f < 100, "lt100", f <= 150, "100_150", f <= 200, "150_200", f <= 250, "200_250",
                             f <= 300, "250_300", f <= 400, "300_400", f <= 500, "400_500", default = "gt500")
model <- function(path, name) {
  p <- fread(path)
  stopifnot(all(c("fpl_proj", "mkt_base", "mkt_scen") %in% names(p)), all(is.finite(p$fpl_proj)))
  p[, band := band_of(fpl_proj)]
  out <- p[, .(base = sum(mkt_base) / 1e6, scen = sum(mkt_scen) / 1e6), by = band]
  setnames(out, c("base", "scen"), paste0(name, c("_base_m", "_scen_m")))
  out
}
tab <- Reduce(function(a, b) merge(a, b, by = "band", all = TRUE),
              list(oep, model(args[1], "v02"), model(args[2], "v0110")))

# Aggregates: everything with a known band, and 300%+ pooled so income re-reporting across the 400% line nets out.
agg <- function(sel, label) {
  s <- tab[band %in% sel, lapply(.SD, sum, na.rm = TRUE), .SDcols = -"band"]
  cbind(band = label, s)
}
known <- setdiff(tab$band, "unknown")
tab <- rbind(tab, agg(known, "all_known"), agg(c("300_400", "400_500", "gt500"), "300plus"),
             agg(c("400_500", "gt500"), "400plus"), agg(c("100_150", "150_200"), "100_200"), fill = TRUE)
pct <- function(a, b) 100 * (b / a - 1)
tab[, `:=`(oep_pct = pct(oep_2025, oep_2026), v02_pct = pct(v02_base_m, v02_scen_m), v0110_pct = pct(v0110_base_m, v0110_scen_m))]
# Overshoot against OEP in percentage points, and each band's change relative to the model's own total,
# which removes the overall level difference between selections and paid enrollment.
tot <- tab[band == "all_known"]
tab[, `:=`(v02_minus_oep = v02_pct - oep_pct, v0110_minus_oep = v0110_pct - oep_pct,
           oep_rel = oep_pct / tot$oep_pct, v02_rel = v02_pct / tot$v02_pct, v0110_rel = v0110_pct / tot$v0110_pct)]
band_order <- c("lt100", "100_150", "150_200", "200_250", "250_300", "300_400", "400_500", "gt500", "unknown",
           "100_200", "300plus", "400plus", "all_known")
tab <- tab[match(band_order, tab$band)]
tab[, oep_share_2025 := 100 * oep_2025 / tot$oep_2025]
tab[, v02_share_base := 100 * v02_base_m / tot$v02_base_m]
fwrite(tab, args[3])
print(tab[, .(band, oep_share_2025 = round(oep_share_2025, 1), v02_share_base = round(v02_share_base, 1),
              oep_pct = round(oep_pct, 1), v02_pct = round(v02_pct, 1), v0110_pct = round(v0110_pct, 1),
              oep_rel = round(oep_rel, 2), v02_rel = round(v02_rel, 2), v0110_rel = round(v0110_rel, 2))])
