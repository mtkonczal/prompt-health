# =============================================================================
# step2b_build_bases.R   (Step 2b, OEP-trim decomposition; pre-registration 3255f97)
# R1. Label-difference check between asec2026_persons_v5.rds and v5_notrim.rds.
# R2. Builds, from the pre-marketplace input reconstructed from v5_notrim (undoing the saved
#     mkt_relabeled / mkt_unlawful_to_off flags; adjust_marketplace() changes nothing else):
#       - validation: adjust_marketplace() with no trim must reproduce v5_notrim and with the
#         default proportional trim (0.30) must reproduce v5, identical() on every column. This
#         also verifies that the new oep_trim_realloc default leaves v5 unchanged.
#       - D5 hybrids from mkt_adjust_split(), a copy of adjust_marketplace() Steps A and B that
#         takes separate CMS targets for each step (validated the same way first):
#           H_B = untrimmed Step A (relabel) + trimmed Step B (projected-income map)   -> D5a
#           H_A = trimmed Step A + untrimmed Step B                                     -> D5b
#       - D6: v5_trim150250 = adjust_marketplace(oep_100_150_target = 0.30, oep_trim_realloc = "150_250").
# Any validation failure stops the script before anything is saved.
# Run from the repository root (single R process):
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/analysis/step2b_build_bases.R
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
t00 <- proc.time()[["elapsed"]]
el <- function() proc.time()[["elapsed"]] - t00
root <- normalizePath(".")
for (f in sort(list.files(file.path(root, "base_file/R"), pattern = "\\.R$", full.names = TRUE))) source(f)

data_dir <- file.path(root, "data/processed/base_file")
res_dir <- file.path(root, "results/step2b_oep_trim_decomp_2026-12")
dir.create(res_dir, showWarnings = FALSE, recursive = TRUE)
p_nt <- readRDS(file.path(data_dir, "asec2026_persons_v5_notrim.rds"))
p_v5 <- readRDS(file.path(data_dir, "asec2026_persons_v5.rds"))
mkt_out <- c("cov_marketplace_adj", "cov_offmarket_adj", "mkt_relabeled", "mkt_unlawful_to_off", "fpl_proj_mkt", "mkt_sub_adj", "mkt_state_group")
M <- function(x) sum(x) / 1e6

# ---- R1: label differences -------------------------------------------------------------------
stopifnot(identical(p_nt$pid, p_v5$pid), identical(names(p_nt), names(p_v5)))
other <- setdiff(names(p_nt), mkt_out)
same_other <- vapply(other, function(v) identical(p_nt[[v]], p_v5[[v]]), logical(1))
if (!all(same_other)) stop("R1: non-marketplace columns differ between v5 and v5_notrim: ", paste(other[!same_other], collapse = ", "), call. = FALSE)
u65 <- p_nt$A_AGE <= 64
dmk <- p_nt$cov_marketplace_adj != p_v5$cov_marketplace_adj
dna <- is.na(p_nt$fpl_proj_mkt) != is.na(p_v5$fpl_proj_mkt)
both <- !is.na(p_nt$fpl_proj_mkt) & !is.na(p_v5$fpl_proj_mkt)
r1 <- data.table::data.table(
  item = c("other_columns_identical", "persons_mkt_label_differs", "wgt_m_mkt_label_differs", "wgt_m_notrim_only_mkt", "wgt_m_v5_only_mkt",
           "persons_relabel_flag_differs", "persons_fpl_proj_na_status_differs", "wgt_m_fpl_proj_changed_both_enrolled",
           "mkt_u65_m_notrim", "mkt_u65_m_v5", "off_u65_m_notrim", "off_u65_m_v5"),
  value = c(length(other), sum(dmk), M(p_nt$wgt[dmk]), M(p_nt$wgt[dmk & p_nt$cov_marketplace_adj == 1]), M(p_nt$wgt[dmk & p_v5$cov_marketplace_adj == 1]),
            sum(p_nt$mkt_relabeled != p_v5$mkt_relabeled), sum(dna), M(p_nt$wgt[both & abs(p_nt$fpl_proj_mkt - p_v5$fpl_proj_mkt) > 1e-9]),
            M(p_nt$wgt[u65] * p_nt$cov_marketplace_adj[u65]), M(p_v5$wgt[u65] * p_v5$cov_marketplace_adj[u65]),
            M(p_nt$wgt[u65] * p_nt$cov_offmarket_adj[u65]), M(p_v5$wgt[u65] * p_v5$cov_offmarket_adj[u65])))
cat(sprintf("[%5.1fs] R1 label-difference check:\n", el())); print(r1)
data.table::fwrite(r1, file.path(res_dir, "r1_label_diff.csv"))

# ---- Reconstruct the pre-marketplace input ---------------------------------------------------
unmkt <- function(px) {
  x <- data.table::copy(px)
  stopifnot(!any(x$mkt_relabeled & x$mkt_unlawful_to_off))
  x[mkt_relabeled == TRUE, `:=`(cov_marketplace_adj = 0L, cov_offmarket_adj = 1L)]
  x[mkt_unlawful_to_off == TRUE, `:=`(cov_marketplace_adj = 1L, cov_offmarket_adj = 0L)]
  x[, c("fpl_proj_mkt", "mkt_sub_adj", "mkt_state_group", "mkt_relabeled", "mkt_unlawful_to_off") := NULL]
  for (a in c("marketplace_adjust", "v5_meta")) data.table::setattr(x, a, NULL)
  x
}
inp <- unmkt(p_nt)
inp_v5 <- unmkt(p_v5)
if (!identical(names(inp), names(inp_v5)) || !all(vapply(names(inp), function(v) identical(inp[[v]], inp_v5[[v]]), logical(1))))
  stop("Reconstructed inputs from v5 and v5_notrim differ.", call. = FALSE)
rm(inp_v5)
cat(sprintf("[%5.1fs] Pre-marketplace input reconstructed (%s rows, identical from v5 and v5_notrim)\n", el(), format(nrow(inp), big.mark = ",")))

same_cols <- function(a, b, nm) {
  cols <- union(names(a), names(b))
  bad <- cols[!vapply(cols, function(v) v %in% names(a) && v %in% names(b) && identical(a[[v]], b[[v]]), logical(1))]
  if (length(bad)) stop("VALIDATION FAILED (", nm, "): columns differ: ", paste(bad, collapse = ", "), call. = FALSE)
  if (!identical(names(a), names(b))) cat("  note: column order differs for ", nm, " (values identical)\n", sep = "")
  cat(sprintf("  PASS %s: %d columns identical\n", nm, length(cols)))
}

# ---- Validation 1: adjust_marketplace() reproduces both saved files ---------------------------
v_nt <- adjust_marketplace(data.table::copy(inp), root, level = "cbo", oep_100_150_target = NA_real_, verbose = FALSE)
same_cols(v_nt$p, p_nt, "adjust_marketplace(no trim) == v5_notrim")
v_v5 <- adjust_marketplace(data.table::copy(inp), root, level = "cbo", oep_100_150_target = 0.30, verbose = FALSE)
same_cols(v_v5$p, p_v5, "adjust_marketplace(0.30, default realloc) == v5")
cat(sprintf("[%5.1fs] Validation 1 passed\n", el()))

# ---- Split copy of adjust_marketplace(): Step A targets from cmsA, Step B map from cmsB --------
# Code is adjust_marketplace() (base_file/R/11_marketplace_adjust.R) with the diagnostics removed and
# `cms` split into cmsA (level target and Step A relabel targets) and cmsB (Step B quantile map).
# Same seed and the same order of random draws.
mkt_adjust_split <- function(p, root, cmsA, cmsB, level = "cbo", seed = 20261125L) {
  T <- mkt_level_target(root, cmsA, level)
  M <- function(x) sum(x) / 1e6
  p[, mkt_state_group := data.table::fifelse(GESTFIPS %in% mkt_nonexp_fips, "nonexp", "exp")]
  p[, `:=`(mkt_ib = mkt_income_band(pe_aca_magi_fpl_pct), mkt_ab = mkt_age_band(A_AGE))]
  u65 <- p$A_AGE <= 64
  p[, mkt_unlawful_to_off := u65 & cov_marketplace_adj == 1 & lawful_present == FALSE]
  p[mkt_unlawful_to_off == TRUE, `:=`(cov_marketplace_adj = 0L, cov_offmarket_adj = 1L)]
  # Step A (cmsA)
  cur <- p[u65 & cov_marketplace_adj == 1]
  pool <- p[u65 & cov_offmarket_adj == 1 & cov_marketplace_adj == 0 & lawful_present == TRUE]
  tg_inc <- cmsA$income[, .(people = sum(people)), by = .(band = data.table::fcase(band %in% c("lt100", "100_138", "138_150"), "100_150", default = band))]
  tg_inc[, target := T * people / sum(people)]
  tg_age <- cmsA$age[, .(age_band, target = T * share)]
  tg_grp <- cmsA$group[, .(state_group, target = T * share)]
  pool[, ib_s := data.table::fifelse(pe_aca_magi_fpl_pct < 100, "lt100", mkt_ib)]
  cells <- pool[, .(w = sum(wgt) / 1e6), by = .(ib_s, mkt_ib, mkt_ab, mkt_state_group)]
  ib_lv <- sort(unique(cells$ib_s)); ab_lv <- sort(unique(cells$mkt_ab)); gr_lv <- c("exp", "nonexp")
  cur_inc <- cur[, .(c = M(wgt)), by = .(band = mkt_ib)]
  cur_age <- cur[, .(c = M(wgt)), by = .(age_band = mkt_ab)]
  cur_grp <- cur[, .(c = M(wgt)), by = .(state_group = mkt_state_group)]
  ci <- match(cells$ib_s, ib_lv); ca <- length(ib_lv) + match(cells$mkt_ab, ab_lv); cg <- length(ib_lv) + length(ab_lv) + match(cells$mkt_state_group, gr_lv)
  rate_of <- function(par) stats::plogis(par[ci] + par[ca] + par[cg])
  agg <- function(add, key, tgt, curv, nm) {
    a <- stats::aggregate(add, by = list(k = key), FUN = sum)
    v <- curv$c[match(tgt[[nm]], curv[[nm]])]; v[is.na(v)] <- 0
    v + data.table::fcoalesce(a$x[match(tgt[[nm]], a$k)], 0)
  }
  loss <- function(par) {
    add <- rate_of(par) * cells$w
    tot <- sum(cur$wgt) / 1e6 + sum(add)
    e_inc <- agg(add, cells$mkt_ib, tg_inc, cur_inc, "band") - tg_inc$target
    e_age <- agg(add, cells$mkt_ab, tg_age, cur_age, "age_band") - tg_age$target
    e_grp <- agg(add, cells$mkt_state_group, tg_grp, cur_grp, "state_group") - tg_grp$target
    100 * (tot - T)^2 + sum(e_inc^2) + sum(e_age^2) + sum(e_grp^2) + 1e-4 * sum(par^2)
  }
  npar <- length(ib_lv) + length(ab_lv) + length(gr_lv)
  fit <- stats::optim(rep(0, npar), loss, method = "BFGS", control = list(maxit = 2000, reltol = 1e-12))
  if (fit$convergence != 0) warning("Marketplace relabel optimizer did not converge: ", fit$convergence, call. = FALSE)
  cells[, rate := rate_of(fit$par)]
  old_seed <- if (exists(".Random.seed", envir = globalenv())) get(".Random.seed", envir = globalenv()) else NULL
  on.exit({ if (is.null(old_seed)) { if (exists(".Random.seed", envir = globalenv())) rm(".Random.seed", envir = globalenv()) }
            else assign(".Random.seed", old_seed, envir = globalenv()) }, add = TRUE)
  set.seed(seed)
  hius <- sort(unique(p$hiu_id))
  u_hiu <- stats::runif(length(hius))
  p[, u_mkt := u_hiu[match(hiu_id, hius)]]
  p[, ib_s := data.table::fifelse(pe_aca_magi_fpl_pct < 100, "lt100", mkt_ib)]
  p[cells, on = .(ib_s, mkt_ib, mkt_ab, mkt_state_group), mkt_rate := i.rate]
  p[, mkt_relabeled := u65 & cov_offmarket_adj == 1 & cov_marketplace_adj == 0 & lawful_present == TRUE & !is.na(mkt_rate) & u_mkt < mkt_rate]
  p[mkt_relabeled == TRUE, `:=`(cov_marketplace_adj = 1L, cov_offmarket_adj = 0L)]
  # Step B (cmsB)
  p[, fpl_proj_mkt := NA_real_]
  enr <- p[u65 & cov_marketplace_adj == 1 & lawful_present == TRUE]
  tu <- enr[, .(w = sum(wgt), fpl = pe_aca_magi_fpl_pct[1], grp = mkt_state_group[1]), by = .(PH_SEQ, tax_unit_ID_pppos)]
  tu[, tie := stats::runif(.N)]
  data.table::setorder(tu, grp, fpl, tie)
  tu[, q := (cumsum(w) - w / 2) / sum(w), by = grp]
  map_one <- function(q, fpl, gname) {
    k <- cmsB$income[state_group == gname]
    f100 <- k[band == "lt100", cdf_hi]
    f500 <- k[band == "400_500", cdf_hi]
    knot_q <- c(f100, k[lo >= 100 & hi <= 500, cdf_hi])
    knot_f <- c(100, 138, 150, 200, 250, 300, 400, 500)
    out <- stats::approx(knot_q, knot_f, xout = pmin(pmax(q, f100), f500), ties = "ordered")$y
    out[q < f100] <- pmin(fpl[q < f100], 99.9)
    out[q > f500] <- pmax(fpl[q > f500], 500)
    out
  }
  tu[, fpl_proj := map_one(q, fpl, grp[1]), by = grp]
  p[tu, on = .(PH_SEQ, tax_unit_ID_pppos), fpl_proj_mkt := i.fpl_proj]
  p[!(u65 & cov_marketplace_adj == 1 & lawful_present == TRUE), fpl_proj_mkt := NA_real_]
  p[, mkt_sub_adj := !is.na(fpl_proj_mkt) & fpl_proj_mkt >= 100 & fpl_proj_mkt <= 400]
  p[, c("u_mkt", "ib_s", "mkt_rate", "mkt_ib", "mkt_ab") := NULL]
  data.table::setorder(p, PH_SEQ, A_LINENO)
  list(p = p[], target = T)
}

cms_nt <- cms_marketplace_targets(root)
cms_tr <- cms_marketplace_targets(root, oep_100_150_target = 0.30)
cms_mid <- cms_marketplace_targets(root, oep_100_150_target = 0.30, oep_trim_realloc = "150_250")

# ---- Validation 2: the split copy reproduces both saved files ----------------------------------
same_cols(mkt_adjust_split(data.table::copy(inp), root, cms_nt, cms_nt)$p, p_nt, "split(notrim, notrim) == v5_notrim")
same_cols(mkt_adjust_split(data.table::copy(inp), root, cms_tr, cms_tr)$p, p_v5, "split(trim, trim) == v5")
cat(sprintf("[%5.1fs] Validation 2 passed\n", el()))

# ---- Builds ---------------------------------------------------------------------------------------
finish <- function(px, nm, step_a, step_b, realloc) {
  data.table::setattr(px, "reweight_meta", attr(p_v5, "reweight_meta"))
  data.table::setattr(px, "v5_meta", c(attr(p_v5, "v5_meta")[setdiff(names(attr(p_v5, "v5_meta")), "oep_100_150_target")],
                                       list(step2b_variant = nm, step_a_targets = step_a, step_b_targets = step_b, oep_trim_realloc = realloc)))
  data.table::setattr(px, "marketplace_adjust", list(level = "cbo", seed = 20261125L, step_a = step_a, step_b = step_b, realloc = realloc,
                                                     built = format(Sys.time()), script = "choice_model/analysis/step2b_build_bases.R"))
  saveRDS(px, file.path(data_dir, sprintf("asec2026_persons_%s.rds", nm)))
  cat(sprintf("[%5.1fs] Saved asec2026_persons_%s.rds\n", el(), nm))
  px
}
h_b <- finish(mkt_adjust_split(data.table::copy(inp), root, cms_nt, cms_tr)$p, "v5_hybridB", "notrim", "trim_0.30_proportional", "proportional")
h_a <- finish(mkt_adjust_split(data.table::copy(inp), root, cms_tr, cms_nt)$p, "v5_hybridA", "trim_0.30_proportional", "notrim", "proportional")
v_mid <- adjust_marketplace(data.table::copy(inp), root, level = "cbo", oep_100_150_target = 0.30, oep_trim_realloc = "150_250", verbose = FALSE)
p_mid <- finish(v_mid$p, "v5_trim150250", "trim_0.30_150_250", "trim_0.30_150_250", "150_250")

# Consistency checks on the hybrids: H_B has v5_notrim's labels, H_A has v5's labels.
stopifnot(identical(h_b$cov_marketplace_adj, p_nt$cov_marketplace_adj), identical(h_b$mkt_relabeled, p_nt$mkt_relabeled),
          identical(h_a$cov_marketplace_adj, p_v5$cov_marketplace_adj), identical(h_a$mkt_relabeled, p_v5$mkt_relabeled))

# ---- Summaries ------------------------------------------------------------------------------------
tg <- data.table::rbindlist(list(cms_nt$income[, .(targets = "notrim", state_group, band, people, share_in_group)],
                                 cms_tr$income[, .(targets = "trim_proportional", state_group, band, people, share_in_group)],
                                 cms_mid$income[, .(targets = "trim_150_250", state_group, band, people, share_in_group)]))
data.table::fwrite(tg, file.path(res_dir, "cms_income_targets_by_variant.csv"))
mkt_sum <- function(px, nm) {
  e <- px[!is.na(fpl_proj_mkt)]; w <- e$wgt; f <- e$fpl_proj_mkt; a <- px$A_AGE <= 64
  data.table::data.table(base = nm, mkt_u65_m = M(px$wgt[a] * px$cov_marketplace_adj[a]), off_u65_m = M(px$wgt[a] * px$cov_offmarket_adj[a]),
                         mkt_lawful_u65_m = M(w), share_lt100 = sum(w[f < 100]) / sum(w), share_100_150 = sum(w[f >= 100 & f <= 150]) / sum(w),
                         share_150_250 = sum(w[f > 150 & f <= 250]) / sum(w), share_250_400 = sum(w[f > 250 & f <= 400]) / sum(w),
                         share_gt400 = sum(w[f > 400]) / sum(w), sub_adj_m = M(px$wgt * px$mkt_sub_adj))
}
ms <- rbind(mkt_sum(p_nt, "v5_notrim"), mkt_sum(p_v5, "v5"), mkt_sum(h_b, "v5_hybridB"), mkt_sum(h_a, "v5_hybridA"), mkt_sum(p_mid, "v5_trim150250"))
print(ms, digits = 4)
data.table::fwrite(ms, file.path(res_dir, "base_variants_marketplace_summary.csv"))
cat(sprintf("trim alpha: proportional %.4f, 150_250 %.4f; realized 100-150 share %.4f / %.4f\n",
            cms_tr$oep_trim$alpha, cms_mid$oep_trim$alpha, cms_tr$oep_trim$realized_share, cms_mid$oep_trim$realized_share))
cat(sprintf("DONE step2b builds in %.1f s\n", el()))
