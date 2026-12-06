# =============================================================================
# p4_t2a_w_stats.R   (NewPath Phase 4, T2a, lead's C2/C3). ANALYSIS ONLY, no scenario is run (builds only, no calibration).
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/p4_t2a_w_stats.R
# Reports, for modes flat and size_mean with esi_passthrough ON: mean wage gain w per holder and per DROPPED holder (offers lost weights from the
# committed T2a decomposition units p4_offer_drop_t2b_<mode>_pt_units_2026-11-29.rds), family-tier share among w > 0 family holders, the singles vs family
# split of the reporter persons with w > 0, and why the singles Medicaid-crossing count is 0.
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
root <- normalizePath("."); for (f in sort(list.files(file.path(root, "choice_model/R"), pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
p <- readRDS(cm_base_file(root)); wm <- function(x, w) sum(x * w) / sum(w); out <- list()
for (mode in c("flat", "size_mean")) {
  prm <- cm_params_from_config(file.path(root, "choice_model/config/s14.R"), esi_contrib_mode = mode, esi_passthrough = TRUE)
  d <- build_singles(p, prm)$d; fam <- build_families(p, prm); hu <- fam$hiu; mem <- fam$mem
  ws <- cm_esi_pt_singles_w(d, prm); w1 <- cm_esi_pt_hiu_w(fam, prm, 1); w2 <- cm_esi_pt_hiu_w(fam, prm, 2)
  # family tier among w > 0 (same rule as cm_esi_pt_hiu_w)
  ph <- function(j) hu[[paste0("offer", j)]] %in% TRUE & mem$policyholder[match(hu[[paste0("pid", j)]], mem$pid)] %in% TRUE
  nd <- numeric(nrow(hu)); r <- rowsum(as.numeric(mem$cov_esi_adj == 1 & !mem$policyholder), mem$h); nd[as.integer(rownames(r))] <- r[, 1]
  ph1 <- ph(1); ph2 <- ph(2); ft1 <- ph1 & nd > 0; ft2 <- ph2 & !ph1 & nd > 0
  hw <- function(j) mem$wgt[match(hu[[paste0("pid", j)]], mem$pid)]          # holder person weight
  H <- readRDS(file.path(root, sprintf("choice_model/output/p4_offer_drop_t2b_%s_pt_units_2026-11-29.rds", mode)))$H
  Wd <- function(src) switch(src, s = ws, f1 = w1, f2 = w2)
  H[, w := mapply(function(s, rr) Wd(s)[rr], src, row)]
  H[, ft := mapply(function(s, rr) if (s == "f1") ft1[rr] else if (s == "f2") ft2[rr] else NA, src, row)]
  fh <- data.table(w = c(w1[w1 > 0], w2[w2 > 0]), wt = c(hw(1)[w1 > 0], hw(2)[w2 > 0]), ft = c(ft1[w1 > 0], ft2[w2 > 0]))
  cat(sprintf("\n== %s ==\n", mode))
  cat(sprintf("singles with w>0: %.2fM holders, mean w $%.0f; family holders with w>0: %.2fM holders, mean w $%.0f; family-tier share of those holders %.1f%% (family-tier w mean $%.0f, single-tier w mean $%.0f)\n",
              sum(d$wgt[ws > 0]) / 1e6, wm(ws[ws > 0], d$wgt[ws > 0]), sum(fh$wt) / 1e6, wm(fh$w, fh$wt), 100 * sum(fh$wt[fh$ft]) / sum(fh$wt), wm(fh$w[fh$ft], fh$wt[fh$ft]), wm(fh$w[!fh$ft], fh$wt[!fh$ft])))
  cat(sprintf("per DROPPED holder (weights = offers lost, 60437): all %.0f; singles %.0f; family %.0f (family-tier share of dropped family holders with w>0: %.1f%%); share of dropped holders with w>0: %.1f%%\n",
              wm(H$w, H$lost), wm(H$w[H$src == "s"], H$lost[H$src == "s"]), wm(H$w[H$src != "s"], H$lost[H$src != "s"]),
              100 * sum(H$lost[H$src != "s" & H$w > 0 & H$ft %in% TRUE]) / sum(H$lost[H$src != "s" & H$w > 0]), 100 * sum(H$lost[H$w > 0]) / sum(H$lost)))
  # reporter split (same definition as the anchors script: persons in units with w > 0 and ptc_reporter TRUE)
  rs <- sum(d$wgt[ws > 0 & d$ptc_reporter %in% TRUE]); dwh <- w1 + w2; rf <- sum(hu$W[dwh > 0 & hu$ptc_reporter %in% TRUE])
  cat(sprintf("reporter units with w>0 (persons): singles %.0f, family HIUs %.0f, total %.0f; singles holders with w>0 that are reporters %.1f%%, family HIUs with w>0 that are reporters %.1f%%\n",
              rs, rf, rs + rf, 100 * sum(d$wgt[ws > 0 & d$ptc_reporter %in% TRUE]) / sum(d$wgt[ws > 0]), 100 * sum(hu$W[dwh > 0 & hu$ptc_reporter %in% TRUE]) / sum(hu$W[dwh > 0])))
  # C3: singles Medicaid crossing
  pl <- poverty_line_2025(d$tax_unit_size, d$GESTFIPS, prm$pov_scale)
  e <- ws > 0
  cat(sprintf("C3 singles with w>0: %.2fM; of them Medicaid-eligible (elig_mcd): %.0f weighted (%d unweighted); with fpl_proj < 138: %.2fM; minimum fpl_proj among them %.0f; minimum fpl_proj among Medicaid-eligible singles with an offer: %s\n",
              sum(d$wgt[e]) / 1e6, sum(d$wgt[e & d$elig_mcd %in% TRUE]), sum(e & d$elig_mcd %in% TRUE), sum(d$wgt[e & d$fpl_proj < 138]) / 1e6, min(d$fpl_proj[e]),
              format(suppressWarnings(min(d$fpl_proj[d$elig_esi %in% TRUE & d$elig_mcd %in% TRUE])))))
  cat(sprintf("   Medicaid-eligible singles with an offer: %.0f weighted (%d unweighted); of them observed ESI-own: %d; singles with offer and fpl_proj < 138: %.2fM weighted\n",
              sum(d$wgt[d$elig_esi %in% TRUE & d$elig_mcd %in% TRUE]), sum(d$elig_esi %in% TRUE & d$elig_mcd %in% TRUE), sum(d$esi_own & d$elig_mcd %in% TRUE),
              sum(d$wgt[d$elig_esi %in% TRUE & d$fpl_proj < 138]) / 1e6))
}
