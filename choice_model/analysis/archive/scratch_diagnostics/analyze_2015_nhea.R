# Scratch: 2015 NHEA payer/service totals and the ratios behind the gap.
# Reads the CP1252 note line cleanly (the raw NHE2024.csv has an em dash in a
# NOTE row that breaks nchar() under a UTF-8 locale).
suppressPackageStartupMessages(library(data.table))

root <- normalizePath(".")
nhe_csv <- "scratch/NHE2024_utf8.csv"

read_nhe <- function(csv) {
  raw <- fread(csv, header = FALSE, skip = 1, colClasses = "character", fill = TRUE,
               strip.white = FALSE, encoding = "UTF-8")
  years <- suppressWarnings(as.integer(unlist(raw[1, -1])))
  raw <- raw[-1]
  section <- NA_character_; parent <- NA_character_
  out <- vector("list", nrow(raw))
  for (i in seq_len(nrow(raw))) {
    lab <- raw[[1]][i]
    indent <- nchar(lab) - nchar(sub("^ +", "", lab))
    name <- trimws(gsub('"', "", lab))
    if (name == "") next
    if (indent == 0) { section <- name; parent <- NA_character_; next }
    if (name %in% c("Federal", "State and Local")) {
      key <- paste0(parent, "|", name)
    } else { key <- name; parent <- name }
    vals <- suppressWarnings(as.numeric(gsub(",", "", unlist(raw[i, -1]))))
    out[[i]] <- data.table(section = section, payer = key, year = years, value_m = vals)
  }
  d <- rbindlist(out)
  d[!is.na(year)]
}

nhe <- read_nhe(nhe_csv)

# The payer rows are the "source of funds" rows directly under each service
# section. Identify rows that are payers by looking at their parentage.
# Simpler: within each section, sum by payer for the rows that are actual
# payers (the indented rows). Let's reconstruct the payer mapping used by the
# pipeline and report the 2015 totals by payer for "Personal Health Care".
phc_payers <- nhe[section == "Personal Health Care" & year == 2015L]
cat("=== NHEA Personal Health Care, 2015, by source of funds ($B) ===\n")
print(phc_payers[order(-value_m), .(payer, value_b = value_m/1000)])

cat("\n=== NHEA 2015, key totals ($B) ===\n")
tot_nhe <- nhe[section == "Total National Health Expenditures" & year == 2015L, sum(value_m)/1000]
tot_phc <- phc_payers[, sum(value_m)/1000]
cat("Total NHE: ", tot_nhe, "\n")
cat("Total PHC: ", tot_phc, "\n")

# Payer aggregates (mapping to the pipeline's payer groups)
map <- list(
  oop = "Out of pocket",
  phi = "Private Health Insurance",
  medicare = "Medicare",
  medicaid = c("Medicaid (Title XIX)", "CHIP (Title XIX and Title XXI)"),
  defense = "Department of Defense",
  va = "Department of Veterans Affairs",
  workers_comp = "Workers' Compensation",
  other_federal = c("Indian Health Services", "Maternal/Child Health|Federal", "Vocational Rehabilitation|Federal",
                    "Other Federal Programs*", "SAMHSA"),
  other_state_local = c("General Assistance", "Maternal/Child Health|State and Local",
                        "Vocational Rehabilitation|State and Local", "Other State and Local Programs**", "School Health"),
  other_source = c("Worksite Health Care", "Other Private Revenues")
)
cat("\n=== 2015 PHC by pipeline payer group ($B) ===\n")
g <- sapply(names(map), function(pg) sum(phc_payers[payer %in% map[[pg]], value_m])/1000)
print(g)

cat("\nPHI + OOP (private-plan relevant) = ", g["phi"] + g["oop"], "\n")
cat("PHI only = ", g["phi"], "\n")
