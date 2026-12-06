# =============================================================================
# p4_t2c_channels.R   (NewPath Phase 4, T2c). ANALYSIS ONLY, OFFLINE: no scenario is run. Splits the change in 60437 offers lost between own_cell and
# firm_avg / size_state into channels, using the stored own_cell holder table (committed p4_offer_drop_t2b_flat_pt_units_2026-11-29.rds: each holder's
# own dW at the solved premium, weight, wtp_w, own-cell P0) and the firm_avg / size_state cells and P0 from eo_holders() (builds only). The dW values
# are the own_cell run's (the premium path differs slightly under the other mixes), so this is a decomposition of the mechanism, not a rerun.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p4_t2c_channels.R
# d = max(0, 1 - P1 / P0), P1 = plogis(qlogis(P0) + kappa x dWbar), dWbar the wtp_w-weighted mean of dW over the cell.
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
root <- normalizePath("."); for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
prm <- cm_params_from_config(file.path(root, "choice_model/config/s14.R"), esi_passthrough = TRUE); kap <- prm$offer_kappa
p <- readRDS(cm_base_file(root)); S <- list(d = build_singles(p, prm)$d); F <- list(fam = build_families(p, prm))
H <- readRDS(file.path(root, "choice_model/output/p4_offer_drop_t2b_flat_pt_units_2026-11-29.rds"))$H
H <- H[, .(src, row, wgt, wtp_w, dW, cell_own = cell, P0_own = P0, d_stored = d, lost_stored = lost)]
for (mx in c("firm_avg", "size_state")) {
  h <- eo_holders(p, S, F, cm_params(offer_mix = mx, esi_passthrough = TRUE)); H <- merge(H, h[, .(src, row, c_x = cell, P_x = P0)], by = c("src", "row"), sort = FALSE)
  setnames(H, c("c_x", "P_x"), c(paste0("cell_", mx), paste0("P0_", mx)))
}
dp <- function(cell, P0, w = H$wtp_w, dW = H$dW) { m <- tapply(w * dW, cell, sum) / tapply(w, cell, sum); db <- m[cell]; pmax(0, 1 - plogis(qlogis(P0) + kap * db) / P0) }
lost <- function(d) sum(H$wgt * d) / 1e6
res <- list(
  own_cell_reproduced = lost(dp(H$cell_own, H$P0_own)),
  own_cell_stored = sum(H$lost_stored) / 1e6,
  firm_avg_both = lost(dp(H$cell_firm_avg, H$P0_firm_avg)),
  firm_avg_dW_pooled_P0_own = lost(dp(H$cell_firm_avg, H$P0_own)),
  firm_avg_P0_pooled_dW_own_cell = lost(dp(H$cell_own, H$P0_firm_avg)),
  size_state_both = lost(dp(H$cell_size_state, H$P0_size_state)),
  size_state_dW_pooled_P0_own = lost(dp(H$cell_size_state, H$P0_own)),
  firm_avg_both_headcount_weights = lost(dp(H$cell_firm_avg, H$P0_firm_avg, w = H$wgt)),
  own_cell_headcount_weights = lost(dp(H$cell_own, H$P0_own, w = H$wgt)),
  firm_avg_both_no_clamp = { dbar <- (tapply(H$wtp_w * H$dW, H$cell_firm_avg, sum) / tapply(H$wtp_w, H$cell_firm_avg, sum))[H$cell_firm_avg]; lost(1 - plogis(qlogis(H$P0_firm_avg) + kap * dbar) / H$P0_firm_avg) },
  own_cell_no_clamp = { dbar <- (tapply(H$wtp_w * H$dW, H$cell_own, sum) / tapply(H$wtp_w, H$cell_own, sum))[H$cell_own]; lost(1 - plogis(qlogis(H$P0_own) + kap * dbar) / H$P0_own) })
r <- data.table(quantity = names(res), offers_lost_M = round(unlist(res), 3)); print(r)
# who: by own wage band, offers lost under own_cell vs firm_avg(both)
H[, wage := eo_wage(p$WSAL_VAL[match(ifelse(src == "s", S$d$pid[row], ifelse(src == "f1", F$fam$hiu$pid1[row], F$fam$hiu$pid2[row])), p$pid)])]
H[, `:=`(d_own = dp(cell_own, P0_own), d_fa = dp(cell_firm_avg, P0_firm_avg))]
w <- H[, .(holders_M = sum(wgt) / 1e6, own_cell_lost_M = sum(wgt * d_own) / 1e6, firm_avg_lost_M = sum(wgt * d_fa) / 1e6, mean_P0_own = sum(wgt * P0_own) / sum(wgt), mean_P0_firm_avg = sum(wgt * P0_firm_avg) / sum(wgt), mean_dW = sum(wgt * dW) / sum(wgt)), by = wage][order(wage)]
print(w); fwrite(r, file.path(root, "choice_model/output/p4_t2c_channels_2026-11-29.csv")); fwrite(w, file.path(root, "choice_model/output/p4_t2c_channels_by_wage_2026-11-29.csv"))
