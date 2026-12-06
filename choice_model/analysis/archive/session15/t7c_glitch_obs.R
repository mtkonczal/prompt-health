# t7c: what the 2026 data say about actual take-up of the fix (reads the saved fwd decomposition; cheap)
suppressPackageStartupMessages(library(data.table))
r <- readRDS("choice_model/output/s15_t7c_decomp_fwd.rds"); m <- r$mem; H <- r$hiu
cut <- 9.96/100 * pmax(H$magi_proj, 0)
H[, `:=`(offer = offer1 | offer2, self_aff = (offer1 & 1530 <= cut) | (offer2 & 1530 <= cut), fam_unaff = 7260 > cut)]
H[, glitch_barred_fix_elig := offer & self_aff & fam_unaff & fpl_proj >= 100]   # barred under glitch rule, family-eligible under the fix
mm <- merge(m, H[, .(h, ptc_reporter, glitch_barred_fix_elig, fpl_proj)], by = "h")
cat("Persons (M) in HIUs that the glitch rule bars but the fix lets in (offer, self-only affordable, family unaffordable, >=100% FPL), by reporter status:\n")
print(mm[glitch_barred_fix_elig == TRUE & on_plan == TRUE, .(persons_M = sum(wgt) / 1e6), by = ptc_reporter], digits = 3)
cat("\nObserved coverage of those on_plan members, by reporter status (M)\n")
print(dcast(mm[glitch_barred_fix_elig == TRUE & on_plan == TRUE, .(M = sum(wgt) / 1e6), by = .(ptc_reporter, obs_type)], ptc_reporter ~ obs_type, value.var = "M", fill = 0), digits = 3)
cat("\nTake-up: share of exposed on_plan persons observed on marketplace/outside plans:\n")
x <- mm[glitch_barred_fix_elig == TRUE & on_plan == TRUE, .(share_mkt = sum(wgt * (obs_type == "MKT")) / sum(wgt), share_off = sum(wgt * (obs_type == "OFF")) / sum(wgt), share_esi = sum(wgt * (obs_type == "ESI")) / sum(wgt), share_un = sum(wgt * (obs_type == "UN")) / sum(wgt), n_M = sum(wgt) / 1e6)]
print(x, digits = 3)
