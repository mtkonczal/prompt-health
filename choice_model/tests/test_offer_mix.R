# =============================================================================
# test_offer_mix.R   (NewPath Phase 4, T2c; R/11_employer_offers.R eo_holders, prm$offer_mix)
# Part 1: parameter checks. Part 2 (real person file; builds only, no calibration, no scenario):
#   - own_cell (default) and the explicit "own_cell" give identical holder tables, and every own_cell cell has the original keys;
#   - firm_avg: no wage key in any cell; cells are size x ind x sgrp, then size x sgrp, then size; same holders, same weights wtp_w;
#   - size_state: cells are size x sgrp or size;
#   - the cell's base offer rate P0 is the (wage-and-salary workers 19-64, weighted) offer share in exactly that cell, clamped to [0.02, 0.98];
#   - every holder of a cell has the same P0 (cells are what share the drop probability), and a worker's own wage band does not change its cell under firm_avg;
#   - eo_drop_probs: with the same dW for all holders, the cell mean dWbar is the wtp_w-weighted mean over the cell.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/tests/test_offer_mix.R
# =============================================================================
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
ok <- function(cond, msg) { if (!isTRUE(cond)) stop("FAIL: ", msg, call. = FALSE); cat("ok  ", msg, "\n") }
errs <- function(expr) inherits(try(force(expr), silent = TRUE), "try-error")
ok(identical(cm_params()$offer_mix, "own_cell") && errs(cm_params(offer_mix = "bogus")) && errs(cm_params(offer_mix = NA_character_)), "default offer_mix own_cell; a bad value is an error")
root <- normalizePath("."); p <- readRDS(cm_base_file(root))
prm0 <- cm_params(); S <- list(d = build_singles(p, prm0)$d); F <- list(fam = build_families(p, prm0))
hd <- eo_holders(p, S, F, prm0); ho <- eo_holders(p, S, F, cm_params(offer_mix = "own_cell"))
hf <- eo_holders(p, S, F, cm_params(offer_mix = "firm_avg")); hs <- eo_holders(p, S, F, cm_params(offer_mix = "size_state"))
ok(identical(hd, ho), "explicit own_cell == default holder table")
keys <- function(h) lapply(strsplit(h$cell, "|", fixed = TRUE), length)
ok(all(unlist(keys(ho)) %in% c(4, 3, 1)) && all(ho$cell[unlist(keys(ho)) == 3] %in% unique(ho$cell)), "own_cell: cells have 4 keys (size|ind|wage|sgrp), 3 (size|wage|sgrp) or 1 (size)")
ok(all(grepl("^(lt100|100_999|1000p|unknown)[|]", hf$cell[unlist(keys(hf)) > 1])) && all(unlist(keys(hf)) %in% c(3, 2, 1)), "firm_avg: cells have 3 keys (size|ind|sgrp), 2 (size|sgrp) or 1 (size)")
ok(!any(grepl("w_lt30k|w_30_70k|w_70kp", hf$cell)) && !any(grepl("w_lt30k|w_30_70k|w_70kp", hs$cell)), "firm_avg and size_state: no wage band in any cell")
ok(all(unlist(keys(hs)) %in% c(2, 1)) && all(grepl("exp$", hs$cell[unlist(keys(hs)) == 2])), "size_state: cells are size|sgrp (or size)")
ok(identical(hf[, .(src, row)], ho[, .(src, row)]) && isTRUE(all.equal(hf$wtp_w, ho$wtp_w)), "same holders, order and WTP weights in every mix")
ok(uniqueN(hf$cell) < uniqueN(ho$cell) && uniqueN(hs$cell) < uniqueN(hf$cell) && uniqueN(hs$cell) <= 8, sprintf("cell counts fall with mixing: own_cell %d, firm_avg %d, size_state %d", uniqueN(ho$cell), uniqueN(hf$cell), uniqueN(hs$cell)))
ok(all(h <- hf[, uniqueN(P0), by = cell]$V1 == 1) && all(hs[, uniqueN(P0), by = cell]$V1 == 1), "every holder of a cell shares one P0")
# wage-band independence under firm_avg: two holders with the same size, ind, sgrp but different wage bands share the cell
hf[, `:=`(size = eo_size(NOEMP), ind = A_MJIND, sgrp = eo_sgrp(GESTFIPS), wage = eo_wage(WSAL_VAL))]
chk <- hf[grepl("[|].*[|]", cell), .(ncell = uniqueN(cell), nwage = uniqueN(wage)), by = .(size, ind, sgrp)][nwage > 1]
ok(nrow(chk) > 20, sprintf("firm_avg: %d (size, ind, sgrp) groups contain several wage bands", nrow(chk)))
w3 <- hf[, .(n_cells = uniqueN(cell)), by = .(size, ind, sgrp)][n_cells > 1]
ok(nrow(w3) < 0.2 * uniqueN(hf[, .(size, ind, sgrp)]), "firm_avg: a (size, ind, sgrp) group is one cell, except where small cells pooled up (fewer than 20% of groups split)")
# P0 equals the weighted offer share among wage-and-salary workers 19-64 in the cell (size|sgrp cells)
wk <- p[A_AGE >= 19 & A_AGE <= 64 & WSAL_VAL > 0]; wk[, `:=`(size = eo_size(NOEMP), sgrp = eo_sgrp(GESTFIPS), offer = NOW_OWNGRP == 1 | ESICOULD == 1)]
cs <- unique(hs$cell[unlist(keys(hs)) == 2])[1]; sp <- strsplit(cs, "|", fixed = TRUE)[[1]]
ref <- wk[size == sp[1] & sgrp == sp[2], sum(wgt * offer) / sum(wgt)]
ok(abs(hs$P0[hs$cell == cs][1] - min(max(ref, 0.02), 0.98)) < 1e-12, sprintf("size_state P0 for cell %s equals the weighted offer share (%.4f)", cs, ref))
# drop probabilities: the cell mean uses the wtp_w weights
set.seed(1); dW <- rnorm(nrow(hf), -500, 300); dp <- eo_drop_probs(hf, dW, 2.45e-4)
c1 <- dp$cell[1]; i <- dp$cell == c1
ok(abs(dp$dWbar[1] - sum(dp$wtp_w[i] * dW[i]) / sum(dp$wtp_w[i])) < 1e-9 && all(abs(dp$d[i] - dp$d[1]) < 1e-12), "eo_drop_probs: cell dWbar is the wtp_w-weighted mean; all holders of a cell share d")
cat("\nALL PASSED: test_offer_mix\n")
