# Scratch: private-plan (PHI + out-of-pocket) NHEA per capita by age x sex,
# compared to MEPS 2015 private (full-year) per-capita by the same age groups.
# This isolates the "typical private plan" concept, unlike the all-payer PHC cut.
suppressPackageStartupMessages({library(data.table); library(haven)})
root <- normalizePath(".")

# ---- NHEA aggregate $ by payer x service x age x sex (2014/2016 -> 2015) ----
agg <- fread("scratch/downloads/age_gender/age and Sex.csv", na.strings = "")
nms <- make.unique(as.character(unlist(agg[1, ])))
agg <- agg[-1]; setnames(agg, nms)
setnames(agg, c("Age Group", "Sex"), c("Age.Group", "Sex2"))
yr <- as.character(c(2002,2004,2006,2008,2010,2012,2014,2016,2018,2020))
agg_long <- melt(agg, id.vars = c("Payer","Service","Age.Group","Sex2"),
                 measure.vars = yr, variable.name = "year", value.name = "dollars_m")
agg_long[, year := as.integer(as.character(year))]
agg_long[, dollars_m := as.numeric(dollars_m)]

# Population by age x sex = total PHC aggregate / total PHC per capita.
phc_tot <- agg_long[Service == "Total Personal Health Care" & Payer == "Total" &
                      Age.Group != "Total" & Sex2 != "Total"]
pop <- phc_tot[year %in% c(2014,2016), .(phc_dollars_m = mean(dollars_m)), by = .(Age.Group, Sex2)]
pc_tot <- fread("scratch/downloads/age_gender/age and Sex percap.csv", na.strings = "")
np <- make.unique(as.character(unlist(pc_tot[1, ]))); pc_tot <- pc_tot[-1]; setnames(pc_tot, np)
setnames(pc_tot, c("Age Group","Sex"), c("Age.Group","Sex2"))
pc_phc <- pc_tot[Service == "Total Personal Health Care" & Age.Group != "Total" & Sex2 != "Total"]
pc_phc_l <- melt(pc_phc, id.vars = c("Age.Group","Sex2"), measure.vars = yr,
                 variable.name="year", value.name="phc_pc")
pc_phc_l[, year := as.integer(as.character(year))]
pc_phc_l[, phc_pc := as.numeric(phc_pc)]
pc15 <- pc_phc_l[year %in% c(2014,2016), .(phc_pc = mean(phc_pc)), by = .(Age.Group, Sex2)]
pop <- merge(pop, pc15, by = c("Age.Group","Sex2"))
pop[, pop_thousands := phc_dollars_m * 1000 / phc_pc]   # dollars_m in $M, phc_pc in $ -> population in thousands

# NHEA PHI + OOP aggregate $ by age x sex (sum over services, 2015 interpolated)
phi_oop <- agg_long[Payer %in% c("Private health Insurance", "Out-of-Pocket") &
                      Age.Group != "Total" & Sex2 != "Total" &
                      Service != "Total Personal Health Care"]
# Sum across services within each year, then average the two years (interpolate).
phi_oop15 <- phi_oop[year %in% c(2014,2016), .(phi_oop_m = sum(dollars_m)), by = .(Age.Group, Sex2, year)]
phi_oop15 <- phi_oop15[, .(phi_oop_m = mean(phi_oop_m)), by = .(Age.Group, Sex2)]
nhea <- merge(pop, phi_oop15, by = c("Age.Group","Sex2"))
nhea[, phi_oop_pc := phi_oop_m * 1000 / pop_thousands]   # $M -> $, / thousands -> per person

# ---- MEPS 2015 private (full-year) PHI + OOP per capita, same age groups -----
env <- new.env(parent = globalenv())
for (f in sort(list.files("base_file/R/health_spending", pattern = "^[0-9].*[.]R$", full.names = TRUE)))
  sys.source(f, envir = env)
f15 <- tail(sort(Sys.glob(file.path(root, "data/raw/meps/h181_*/h181.ssp"))), 1)
d15 <- env$read_meps_fyc(f15, "15")
d15[, agegrp := data.table::fcase(age <= 18, "0-18", age <= 44, "19-44", age <= 64, "45-64",
                                  age <= 84, "65-84", default = "85+")]
d15[, sex := ifelse(female == 1, "Females", "Males")]
# private-plan dollars in MEPS = PRV + OPR + SLF cells (phi + oop), all services
cells <- env$cell_names()
phi_cells <- cells[grepl("__phi$", cells)]; oop_cells <- cells[grepl("__oop$", cells)]
d15[, phi_oop_priv := rowSums(.SD), .SDcols = c(phi_cells, oop_cells)]
priv <- d15[agegrp %in% c("0-18","19-44","45-64") & full_year_private == TRUE]
meps <- priv[, .(meps_priv_phi_oop_pc = sum(phi_oop_priv * PERWT) / sum(PERWT)), by = .(agegrp, sex)]

# ---- join and compare ---------------------------------------------------------
setnames(nhea, c("Age.Group","Sex2"), c("agegrp","sex"))
m <- merge(meps, nhea[, .(agegrp, sex, nhea_phi_oop_pc = phi_oop_pc)], by = c("agegrp","sex"))
m[, nhea_over_meps_private := nhea_phi_oop_pc / meps_priv_phi_oop_pc]
setorder(m, agegrp, sex)

cat("=== NHEA (PHI+OOP) per capita vs MEPS 2015 private full-year (PHI+OOP), by age x sex ===\n")
print(m[, .(agegrp, sex, meps_priv = round(meps_priv_phi_oop_pc), nhea_phi_oop = round(nhea_phi_oop_pc),
            nhea_over_meps = round(nhea_over_meps_private, 3))], row.names = FALSE)

cat("\n=== CBO Figure 9 implied scaling (private, aligned/raw) for reference ===\n")
cat("kids 1.60 | male 19-39 1.36 | female 19-39 1.37 | male 40-64 1.87 | female 40-64 1.40\n")
cat("(note: CBO 19-39 maps to part of NHEA 19-44; CBO 40-64 maps to NHEA 45-64 plus ages 40-44)\n")
