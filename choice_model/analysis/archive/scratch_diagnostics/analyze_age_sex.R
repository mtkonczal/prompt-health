# Scratch: compare NHEA Age-Sex PHC per capita (CMS, even years) to MEPS 2015
# raw per-capita by the SAME age groups, and to CBO's Figure 9 implied scaling.
# The CMS age groups are 0-18, 19-44, 45-64, 65-84, 85+ (not CBO's 19-39 / 40-64),
# so this is a coarser comparison than Figure 9, but it tests the DIRECTION of the
# age gradient in the NHEA/MEPS gap.
suppressPackageStartupMessages({library(data.table); library(haven)})

root <- normalizePath(".")

# ---- NHEA PHC per capita by age x sex, from the CMS CSV ---------------------
# The CSV's quoted header row is not auto-detected by fread (all first-row cells
# are strings, including the year labels), so read it in and promote row 1.
pc <- fread("scratch/downloads/age_gender/age and Sex percap.csv", na.strings = "")
nms <- make.unique(as.character(unlist(pc[1, ])))
pc <- pc[-1]
setnames(pc, nms)
setnames(pc, c("Age Group", "Sex"), c("Age.Group", "Sex2"))
phc <- pc[Service == "Total Personal Health Care" & Age.Group != "Total" & Sex2 != "Total"]
phc_long <- melt(phc, id.vars = c("Age.Group", "Sex2"),
                 measure.vars = as.character(c(2002,2004,2006,2008,2010,2012,2014,2016,2018,2020)),
                 variable.name = "year", value.name = "phc_pc")
phc_long[, year := as.integer(as.character(year))]
# interpolate 2015 = mean of 2014 and 2016
p15 <- phc_long[year %in% c(2014, 2016), .(phc_pc_2015 = mean(phc_pc)), by = .(Age.Group, Sex2)]

# ---- MEPS 2015 raw per-capita, same age groups, all coverage -----------------
env <- new.env(parent = globalenv())
for (f in sort(list.files("base_file/R/health_spending", pattern = "^[0-9].*[.]R$", full.names = TRUE)))
  sys.source(f, envir = env)
f15 <- tail(sort(Sys.glob(file.path(root, "data/raw/meps/h181_*/h181.ssp"))), 1)
d15 <- env$read_meps_fyc(f15, "15")
d15[, agegrp := data.table::fcase(age <= 18, "0-18", age <= 44, "19-44", age <= 64, "45-64",
                                  age <= 84, "65-84", default = "85+")]
d15[, sex := ifelse(female == 1, "Females", "Males")]
meps <- d15[, .(meps_pc = sum(TOTEXP * PERWT) / sum(PERWT)), by = .(agegrp, sex)]

# ---- join and ratio -----------------------------------------------------------
setnames(p15, c("Age.Group", "Sex2"), c("agegrp", "sex"))
m <- merge(meps, p15, by = c("agegrp", "sex"))
m[, nhea_over_meps := phc_pc_2015 / meps_pc]
setorder(m, agegrp, sex)

cat("=== NHEA PHC per capita (2015, interpolated) vs MEPS 2015 raw, by age x sex ===\n")
print(m[, .(agegrp, sex, meps_pc = round(meps_pc), nhea_phc_pc = round(phc_pc_2015),
            nhea_over_meps = round(nhea_over_meps, 3))], row.names = FALSE)

# ---- CBO Figure 9 implied scaling, for reference ------------------------------
cat("\n=== CBO Figure 9 implied scaling (aligned MEPS / raw MEPS), private under 65 ===\n")
cbo <- data.table(
  group = c("kids_0_18", "male_19_39", "female_19_39", "male_40_64", "female_40_64"),
  raw = c(2041, 2135, 4001, 5283, 7243),
  aligned = c(3257, 2896, 5471, 9905, 10110))
cbo[, multiple := round(aligned / raw, 3)]
print(cbo, row.names = FALSE)

# Also: NHEA PHC per capita for the under-65 working-age population overall,
# for a rough level check against CBO's ~$6,700 (private) and ~$7,000 (aligned).
cat("\n=== NHEA PHC per capita 2015 (all payers), by broad age group ===\n")
tot <- phc_long[year %in% c(2014,2016), .(phc_pc = mean(phc_pc)), by = Age.Group]
print(tot[order(Age.Group)], row.names = FALSE)
