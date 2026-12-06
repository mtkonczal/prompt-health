# Summaries of the t7c decomposition (reads s15_t7c_decomp_{fwd,rev}.rds; cheap, no model setup).
#   Rscript choice_model/analysis/t7c_glitch_report.R [fwd|rev]
suppressPackageStartupMessages(library(data.table))
args <- commandArgs(TRUE); dir <- if (length(args)) args[1] else "fwd"
r <- readRDS(sprintf("choice_model/output/s15_t7c_decomp_%s.rds", dir)); m <- r$mem; H <- r$hiu
tys <- c("ESI", "MCD", "MKT", "OFF", "UN")
for (t in tys) m[[paste0("d_", t)]] <- m[[paste0("s_", t)]] - m[[paste0("b_", t)]]
M <- function(x) round(x / 1e6, 3)
cat("\n== direction", dir, "== national changes (M persons), members\n")
print(round(sapply(tys, function(t) sum(m$wgt * m[[paste0("d_", t)]])) / 1e6, 3))
cat("\nNewly credit-eligible persons (M):", M(sum(m$wgt * m$new_elig)), "\n")
H[, newH := n_elig_s > n_elig_b]
cat("HIUs (weighted persons) with a newly eligible member (M persons in those HIUs):", M(sum(H[newH == TRUE, W])), "of", M(sum(H$W)), "\n")
dtab <- function(by) {
  m[, g := by(.SD)]
  m[, .(newly_elig_M = sum(wgt * new_elig) / 1e6, dUN = sum(wgt * d_UN) / 1e6, dMKT = sum(wgt * d_MKT) / 1e6, dOFF = sum(wgt * d_OFF) / 1e6,
        dESI = sum(wgt * d_ESI) / 1e6, dMCD = sum(wgt * d_MCD) / 1e6), by = g][order(g)]
}
cat("\n-- by age group (all modeled members)\n")
print(dtab(function(d) cut(d$A_AGE, c(-1, 5, 18, 25, 44, 64, 200), labels = c("0-5", "6-18", "19-25", "26-44", "45-64", "65+"))), digits = 3)
cat("\n-- by role: worker (offer holder) / other adult / child\n")
print(dtab(function(d) fifelse(d$worker, "worker(offer holder)", fifelse(d$A_AGE < 19, "child", "other adult"))), digits = 3)
cat("\n-- by observed coverage type of the member\n")
print(dtab(function(d) d$obs_type), digits = 3)
cat("\n-- by pub flag (Medicaid/CHIP eligible)\n")
print(dtab(function(d) fifelse(d$pub, "pub", "not pub")), digits = 3)
mh <- merge(m, H[, .(h, fpl_proj, n_pub, n_kids, n_heads, n_mod, newH, obs_alt, cr_b, cr_s, fw, wind, newt)], by = "h")
mh[, fband := cut(fpl_proj, c(-1, 100, 138, 200, 250, 300, 400, 1e5), labels = c("<100", "100-138", "138-200", "200-250", "250-300", "300-400", ">400"))]
mh[, ftype := fifelse(n_heads >= 2 & n_kids > 0, "couple+kids", fifelse(n_heads >= 2, "couple, no kids", fifelse(n_kids > 0, "single parent", "other")))]
m2 <- copy(m);
tabby <- function(key) {
  d <- mh[, .(newly_elig_M = sum(wgt * new_elig) / 1e6, dUN = sum(wgt * d_UN) / 1e6, dMKT = sum(wgt * d_MKT) / 1e6, dOFF = sum(wgt * d_OFF) / 1e6,
              dESI = sum(wgt * d_ESI) / 1e6, dMCD = sum(wgt * d_MCD) / 1e6), by = key][order(get(key))]
  print(d, digits = 3)
}
cat("\n-- by HIU projected income (FPL %)\n"); tabby("fband")
cat("\n-- by HIU type\n"); tabby("ftype")
cat("\n-- by HIU has a pub (Medicaid/CHIP-eligible) member\n"); mh[, haspub := n_pub > 0]; tabby("haspub")
cat("\n-- by HIU observed alternative (base)\n"); tabby("obs_alt")
# Newly eligible persons by prior coverage x age
cat("\n-- newly eligible persons (M) by obs_type x role\n")
print(dcast(m[new_elig == TRUE, .(M = sum(wgt) / 1e6, role = fifelse(worker, "worker", fifelse(A_AGE < 19, "child", "adult"))), by = obs_type],
            obs_type ~ role, value.var = "M", fill = 0), digits = 3)

cat("\n== OUTLAY ($B per year, factor 1)\n")
tot <- H[, .(base = sum(fw * cr_b) / 1e9, scen = sum(fw * cr_s) / 1e9, change = sum(fw * (cr_s - cr_b)) / 1e9, windfall = sum(fw * wind) / 1e9, new_takers = sum(fw * newt) / 1e9)]
print(tot, digits = 3)
cat("outlay change by HIU income band ($B), and per net new nongroup person ($)\n")
H[, fband := cut(fpl_proj, c(-1, 100, 138, 200, 250, 300, 400, 1e5), labels = c("<100", "100-138", "138-200", "200-250", "250-300", "300-400", ">400"))]
H[, dMKTOFF := (Ps_MKT + Ps_SM - Pb_MKT - Pb_SM) + (Ps_OFF - Pb_OFF)]
mm <- m[, .(dng = sum(wgt * (d_MKT + d_OFF))), by = h]; H <- merge(H, mm, by = "h")
by_f <- H[, .(outlay_B = sum(fw * (cr_s - cr_b)) / 1e9, windfall_B = sum(fw * wind) / 1e9, nongroup_M = sum(dng) / 1e6), by = fband][order(fband)]
by_f[, per_new_nongroup := 1e3 * outlay_B / nongroup_M]; print(by_f, digits = 3)
cat("\nOutlay change by observed alt group of HIU (base)\n")
by_o <- H[, .(outlay_B = sum(fw * (cr_s - cr_b)) / 1e9, windfall_B = sum(fw * wind) / 1e9, nongroup_M = sum(dng) / 1e6, W_M = sum(W) / 1e6), by = obs_alt][order(-abs(outlay_B))]
print(by_o[1:12], digits = 3)
cat("\nAlternative-level change in HIU-average probability mass\n"); print(r$alt[abs(dW) > 1e3][order(-abs(dW))], digits = 3)
