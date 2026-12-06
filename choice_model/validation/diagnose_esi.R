# =============================================================================
# diagnose_esi.R
# Where does the employer-coverage decline under enhanced credits come from?
# Decomposes the change in people with employer coverage (type ESI) by unit,
# by family alternative, and by income band, and checks who is credit-eligible.
#   OMP_NUM_THREADS=1 Rscript choice_model/validation/diagnose_esi.R beta theta spend_scale
#   (2021 log-utility form: prefix HISIM_UTILITY_FORM=2021)
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
args <- as.numeric(commandArgs(trailingOnly = TRUE))
prm <- cm_params_from_env(); sched <- applicable_pct_schedules()
if (length(args) >= 3) { prm$beta <- args[1]; prm$un_debt_theta <- args[2]; prm$spend_scale <- args[3] }
cat(sprintf("Utility form %s; parameters: beta %.3g, theta %.3f, spend_scale %.4f\n", prm$utility_form, prm$beta, prm$un_debt_theta, prm$spend_scale))
p <- readRDS(cm_base_file_from_env(root))   # v4 default; HISIM_BASE_FILE overrides
plans <- build_plan_designs(p, prm)
S <- setup_singles(p, prm, sched$current_law_2026, plans)
F <- setup_families(p, prm, sched$current_law_2026, plans)
b <- eval_both(S, F, prm, sched$current_law_2026, 1)
e <- solve_premiums(S, F, prm, sched$enhanced, b$R, verbose = FALSE, base = b)   # base: silver-only loading (default since session 11)
M <- function(x) round(sum(x) / 1e6, 3)

cat(sprintf("\nESI change: singles %+.2fM, families %+.2fM\n",
            e$s_enr[group == "ESI", predicted] - b$s_enr[group == "ESI", predicted],
            e$f_enr[group == "ESI", predicted] - b$f_enr[group == "ESI", predicted]))
# Families: change in people of each coverage type, by alternative.
dP <- e$fP - b$fP
by_alt <- rbindlist(lapply(fm_alts, function(a) data.table(alt = a, d_people = M(dP[, a] * F$fam$hiu$W),
                                                          d_esi = M(dP[, a] * F$tc$W$ESI[, a]), d_mkt = M(dP[, a] * F$tc$W$MKT[, a]),
                                                          d_un = M(dP[, a] * F$tc$W$UN[, a]))))
cat("\nFamilies: change in people by alternative, and in the ESI / marketplace / uninsured members those alternatives carry (millions):\n")
print(by_alt[order(d_esi)], digits = 3)
# Families losing ESI, by income band and credit status.
hu <- F$fam$hiu
d_esi_h <- rowSums(dP * F$tc$W$ESI)
x <- data.table(fpl = cut(hu$fpl_proj, c(-Inf, 100, 138, 250, 400, 600, Inf)), d_esi = d_esi_h,
                aff_family = hu$affordable_family, any_elig_enh = hu$n_ptc_elig > 0)
cat("\nFamilies: ESI change by projected income band and whether the family coverage offer is affordable (millions):\n")
print(dcast(x[, .(d = M(d_esi)), by = .(fpl, aff_family)], fpl ~ aff_family, value.var = "d"), digits = 3)
cat("\nFamilies: ESI change by whether any member is credit-eligible (before income cap):\n")
print(x[, .(d = M(d_esi)), by = any_elig_enh])
# Saved for comparing utility forms (session 7).
tag <- sprintf("%s_%s_b%.3g_t%.2g", format(Sys.time(), "%Y%m%d_%H%M%S"), if (prm$utility_form == "2021") "u2021" else "u2019", prm$beta, prm$un_debt_theta)
fwrite(rbind(x[, .(cut = "fpl_x_affordable_family", fpl = as.character(fpl), grp = as.character(aff_family), d_esi)][, .(d_esi_m = sum(d_esi) / 1e6), by = .(cut, fpl, grp)],
             x[, .(cut = "any_credit_eligible", fpl = "all", grp = as.character(any_elig_enh), d_esi)][, .(d_esi_m = sum(d_esi) / 1e6), by = .(cut, fpl, grp)],
             data.table(cut = "unit", fpl = "all", grp = c("singles", "families"),
                        d_esi_m = c(e$s_enr[group == "ESI", predicted] - b$s_enr[group == "ESI", predicted],
                                    e$f_enr[group == "ESI", predicted] - b$f_enr[group == "ESI", predicted]))),
       file.path(root, sprintf("choice_model/output/diagnose_esi_%s.csv", tag)))
cat("Wrote diagnose_esi output tagged", tag, "\n")
