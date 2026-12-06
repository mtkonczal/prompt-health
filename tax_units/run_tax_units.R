# =============================================================================
# run_tax_units.R   (CBO's 1a_run_all.do)
#
# Build CBO-style tax filing units from the Census public-use CPS ASEC.
#
# Usage, from the cracking_HISIM2 project folder:
#   Rscript tax_units/run_tax_units.R          # survey years 2023-2026
#   Rscript tax_units/run_tax_units.R 2025     # one survey year (= tax year 2024)
#
# Writes to tax_units/output/ for each survey year SY (tax year TY = SY - 1):
#   Tax_Units_Roster_CPS_CY_TY.rds          person roster, final pass
#   Tax_Units_Roster_AllPasses_CPS_CY_TY.rds CBO's roster layout, all 4 passes
#   Tax_Units_CPS_CY_TY.rds                 return-level file
#   Kinships_in_Tax_Units_CPS_CY_TY.csv     CBO's kinship table layout
#   CPS_CBO_Incomes_Crosswalk_CY_TY.csv     CBO's crosswalk layout
# and, when CBO published outputs for that year, validation_vs_cbo.csv.
# The run stops with an error if any validated cell differs from CBO.
#
# Note: do not run R from inside references/code_releases/github/; some repos
# there ship an .Rprofile. This script only READS CBO's CSVs from there.
# =============================================================================

suppressPackageStartupMessages(library(data.table))

root <- normalizePath(".")
if (!dir.exists(file.path(root, "tax_units", "R"))) {
  stop("Run this from the cracking_HISIM2 project folder: Rscript tax_units/run_tax_units.R [survey_year]", call. = FALSE)
}
for (f in sort(list.files(file.path(root, "tax_units", "R"), pattern = "\\.R$", full.names = TRUE))) source(f)

args <- commandArgs(trailingOnly = TRUE)
years <- if (length(args) == 0) 2023:2026 else as.integer(args)
if (anyNA(years) || any(years < 2000)) stop("Survey year must be a 4-digit year, e.g. 2025.", call. = FALSE)

out_dir <- file.path(root, "tax_units", "output")
cbo_dir <- file.path(root, "references", "code_releases", "github", "CPS-tax-filing-units", "outputs")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

find_raw_dir <- function(sy) {
  dirs <- sort(Sys.glob(file.path(root, "data", "raw", "census_asec", sprintf("asec%d_*", sy))))
  if (length(dirs) == 0) stop(sprintf("No Census ASEC download for survey year %d under data/raw/census_asec/", sy), call. = FALSE)
  tail(dirs, 1)
}

vals <- list()
run_info <- list()
for (sy in years) {
  raw_dir <- find_raw_dir(sy)
  t0 <- proc.time()[["elapsed"]]
  res <- build_tax_units(raw_dir, sy)
  secs <- proc.time()[["elapsed"]] - t0
  ty <- res$cfg$year

  saveRDS(res$roster,     file.path(out_dir, sprintf("Tax_Units_Roster_CPS_CY_%d.rds", ty)))
  saveRDS(res$roster_all, file.path(out_dir, sprintf("Tax_Units_Roster_AllPasses_CPS_CY_%d.rds", ty)))
  saveRDS(res$units,      file.path(out_dir, sprintf("Tax_Units_CPS_CY_%d.rds", ty)))
  kin_csv <- res$kin_tab[, list(year, pass, married, status_on_tax_return, kinship_to_head,
                                survey_obs_count, population_in_mln)]
  fwrite(kin_csv, file.path(out_dir, sprintf("Kinships_in_Tax_Units_CPS_CY_%d.csv", ty)))
  if (!is.null(res$crosswalk)) fwrite(res$crosswalk, file.path(out_dir, sprintf("CPS_CBO_Incomes_Crosswalk_CY_%d.csv", ty)))

  v <- validate_vs_cbo(res, cbo_dir)
  if (!is.null(v)) vals[[as.character(ty)]] <- v
  run_info[[as.character(sy)]] <- data.table(survey_year = sy, tax_year = ty, raw_dir = basename(raw_dir),
                                             persons = nrow(res$roster), returns = nrow(res$units),
                                             seconds = round(secs, 1))
  cat(sprintf("  survey year %d done in %.1f s: %s persons, %s returns\n\n", sy, secs,
              format(nrow(res$roster), big.mark = ","), format(nrow(res$units), big.mark = ",")))
}

info <- rbindlist(run_info)
info[, built_at := format(Sys.time(), "%Y-%m-%d %H:%M:%S")]
fwrite(info, file.path(out_dir, sprintf("run_info_%s.csv", format(Sys.time(), "%Y%m%d_%H%M%S"))))
print(info)

# ---- Validation against CBO's published outputs ----------------------------------
if (length(vals) > 0) {
  vl <- validation_long(vals)
  vfile <- file.path(out_dir, "validation_vs_cbo.csv")
  # When only some years were run, keep the other years' rows from earlier runs.
  if (file.exists(vfile) && length(years) < 4) {
    old <- fread(vfile)
    old <- old[!year %in% vl$year]
    vl <- rbindlist(list(old, vl), fill = TRUE, use.names = TRUE)
  }
  setorder(vl, year, table, row)
  fwrite(vl, vfile)

  summ <- vl[year %in% sapply(vals, function(v) v$kin$year[1]),
             list(cells = .N, matched = sum(match), mismatched = sum(!match),
                  persons_compared = sum(our_value[table == "kinships"], na.rm = TRUE),
                  max_abs_pop_diff = suppressWarnings(max(abs(pop_diff), na.rm = TRUE))),
             by = list(year, table)]
  summ[is.infinite(max_abs_pop_diff), max_abs_pop_diff := NA]
  cat("\n================ Validation vs CBO published outputs ================\n")
  print(summ)
  bad <- vl[match == FALSE & year %in% summ$year]
  if (nrow(bad) > 0) {
    cat("\nMISMATCHES:\n"); print(bad)
    stop(sprintf("%d cell(s) differ from CBO's published outputs; see %s", nrow(bad), vfile), call. = FALSE)
  }
  cat("All compared cells match CBO exactly (counts) and to 3-decimal rounding (population).\n")
}
