# D34 wave 1 shared model run (registered in docs/research/preregistrations/validation_scorecard_d34_wave1_decisions.md).
# One v0.2 run on the 2026 base: calibrate on current_law_2026 (the observed 2026 state), solve premiums under
# enhanced. Arm "base" = current law, arm "scen" = enhanced (the v0.1.10 trace orientation). Employer offers fixed.
# Writes one row per modeled person (singles from sP, family members via fm_member_type) and reconciles to market().
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/validation_v2/06_d34_person_level_2026.R
library(data.table)
setDTthreads(1L)
config <- "choice_model/config/v02_literature.R"
hash_file <- "choice_model/config/v02_literature.sha256"
out <- "choice_model/output/d34_v02"
stopifnot(file.exists(config), file.exists(hash_file),
          system2("shasum", c("-a", "256", "-c", hash_file), stdout = FALSE) == 0L)
dir.create(out, recursive = TRUE, showWarnings = FALSE)
t0 <- Sys.time()
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/validation_v2/tier1_gnl.R")
stopifnot(tier1_enable_gnl_kernel())

metals <- c("B", "S", "G")
schedules <- applicable_pct_schedules()

# market() is copied without edits from choice_model/validation_v2/02_backcast_real_world.R (the D80 definition).
market <- function(S, F, e, states = NULL) {
  stopifnot(is.null(e$fk))
  s <- S$d
  h <- F$fam$hiu
  sw <- s$wgt
  fw <- rep(1, nrow(h))
  if (!is.null(states)) {
    sw <- sw * (s$GESTFIPS %in% states)
    fw <- fw * (h$GESTFIPS %in% states)
  }
  mass_s <- e$sP[, paste0("m", metals)] * sw
  market_family <- lapply(metals, function(tier) {
    a <- c(paste0("m", tier), paste0("SM", 1:2, tier))
    F$tc$W$MKT[, a] * e$fP[, a] * fw
  })
  mkt_s <- rowSums(mass_s)
  mkt_f <- Reduce(`+`, lapply(market_family, rowSums))
  off_s <- sw * rowSums(e$sP[, c("oB", "oS", "oG")])
  off_f <- fw * rowSums(F$tc$W$OFF * e$fP)
  group_count <- function(s_pop, f_pop, s_mass = mkt_s, f_mass = mkt_f) {
    sum(s_mass[s_pop], f_mass[f_pop]) / 1e6
  }
  mkt <- (sum(mkt_s) + sum(mkt_f)) / 1e6
  off <- (sum(off_s) + sum(off_f)) / 1e6
  share <- (colSums(mass_s) + vapply(market_family, sum, numeric(1))) / (mkt * 1e6) * 100
  cs <- e$sp$csr != "S"
  cf <- cbind(e$fp$csr != "S", e$fp$csr_sm[[1]] != "S", e$fp$csr_sm[[2]] != "S")
  c(marketplace = mkt, individual_market = mkt + off,
    marketplace_gt400 = group_count(s$fpl_proj > 400, h$fpl_proj > 400),
    individual_market_gt400 = group_count(s$fpl_proj > 400, h$fpl_proj > 400,
                                           mkt_s + off_s, mkt_f + off_f),
    marketplace_250_300 = group_count(s$fpl_proj > 250 & s$fpl_proj <= 300,
                                       h$fpl_proj > 250 & h$fpl_proj <= 300),
    marketplace_300_400 = group_count(s$fpl_proj > 300 & s$fpl_proj <= 400,
                                       h$fpl_proj > 300 & h$fpl_proj <= 400),
    marketplace_250_400 = group_count(s$fpl_proj > 250 & s$fpl_proj <= 400,
                                       h$fpl_proj > 250 & h$fpl_proj <= 400),
    bronze = unname(share[1]), silver = unname(share[2]), gold = unname(share[3]),
    csr = 100 * (sum(mass_s[cs, 2]) + sum(market_family[[2]] * cf)) / (mkt * 1e6))
}

# Per-person mass by arm. Mass = person weight x probability. Marketplace mass is split by metal tier
# (singles: sP mB/mS/mG; family members: fm_tier of the alternative whose fm_member_type is MKT).
# Also returns the unweighted marketplace probability (for the CPS-sample count behind exclusion rule 4).
person_table <- function(bc, e_base, e_scen) {
  s <- bc$S$d; mem <- bc$F$fam$mem; h <- bc$F$fam$hiu
  stopifnot(all(c("pid", "A_AGE", "GESTFIPS", "fpl", "fpl_proj", "wgt") %in% names(s)))
  stopifnot(all(c("pid", "A_AGE", "wgt", "h") %in% names(mem)), all(c("GESTFIPS", "fpl", "fpl_proj") %in% names(h)))
  arm_single <- function(e) {
    m <- e$sP[, paste0("m", metals), drop = FALSE]
    list(B = s$wgt * m[, 1], S = s$wgt * m[, 2], G = s$wgt * m[, 3],
         off = s$wgt * rowSums(e$sP[, c("oB", "oS", "oG")]), p = rowSums(m))
  }
  arm_family <- function(e) {
    z <- function() numeric(nrow(mem))
    m <- list(B = z(), S = z(), G = z(), off = z(), p = z())
    for (a in fm_alts) {
      kind <- fm_member_type(a, fm_member_cover(mem, a))
      pr <- e$fP[mem$h, a]
      if (!is.na(fm_tier[[a]])) {
        mk <- kind == "MKT"
        m[[fm_tier[[a]]]] <- m[[fm_tier[[a]]]] + mem$wgt * pr * mk
        m$p <- m$p + pr * mk
        m$off <- m$off + mem$wgt * pr * (kind == "OFF")
      } else {
        stopifnot(!any(kind %in% c("MKT", "OFF")))
      }
    }
    m
  }
  one <- function(arm, es, ef) {
    out <- c(mkt_B = "B", mkt_S = "S", mkt_G = "G", off = "off", pmkt = "p")
    setNames(lapply(out, function(k) c(es[[k]], ef[[k]])), paste0(names(out), "_", arm))
  }
  bs <- arm_single(e_base); bf <- arm_family(e_base)
  ss <- arm_single(e_scen); sf <- arm_family(e_scen)
  d <- data.table(pid = c(s$pid, mem$pid),
                  source = rep(c("single", "family"), c(nrow(s), nrow(mem))),
                  GESTFIPS = c(s$GESTFIPS, h$GESTFIPS[mem$h]),
                  age = c(s$A_AGE, mem$A_AGE),
                  wgt = c(s$wgt, mem$wgt),
                  fpl = c(s$fpl, h$fpl[mem$h]),
                  fpl_proj = c(s$fpl_proj, h$fpl_proj[mem$h]))
  d[, PH_SEQ := pid %/% 100L]   # verified equal to PH_SEQ in the base file; checked again in main
  d <- cbind(d, as.data.table(one("base", bs, bf)), as.data.table(one("scen", ss, sf)))
  d[, `:=`(mkt_base = mkt_B_base + mkt_S_base + mkt_G_base, mkt_scen = mkt_B_scen + mkt_S_scen + mkt_G_scen)]
  stopifnot(!anyDuplicated(d$pid))
  d
}

prm <- cm_params_from_config(config)
p <- readRDS(cm_base_file(file = prm$base_file))
stopifnot(all(p$pid %/% 100L == p$PH_SEQ))
bc <- calibrate_baseline(p, prm, schedules$current_law_2026)
t1 <- Sys.time()
after <- solve_premiums(bc$S, bc$F, prm, schedules$enhanced, bc$R0, verbose = FALSE, base = bc$base_eval, b0 = bc$b0)
t2 <- Sys.time()

pl <- person_table(bc, bc$base_eval, after)
pl[, PH_SEQ_file := p$PH_SEQ[match(pid, p$pid)]]
stopifnot(!anyNA(pl$PH_SEQ_file), all(pl$PH_SEQ == pl$PH_SEQ_file))
pl[, PH_SEQ_file := NULL]

mk_base <- market(bc$S, bc$F, bc$base_eval)
mk_scen <- market(bc$S, bc$F, after)
rel <- function(a, b) abs(a - b) / max(abs(b), 1e-12)
chk <- function(arm, e_mk) {
  sfx <- paste0("_", arm)
  mkt <- pl[, sum(get(paste0("mkt", sfx)))] / 1e6
  off <- pl[, sum(get(paste0("off", sfx)))] / 1e6
  gt <- pl[fpl_proj > 400, sum(get(paste0("mkt", sfx)))] / 1e6
  tiers <- pl[, c(sum(get(paste0("mkt_B", sfx))), sum(get(paste0("mkt_S", sfx))), sum(get(paste0("mkt_G", sfx))))]
  data.table(arm = arm,
             quantity = c("marketplace", "individual_market", "marketplace_gt400", "bronze", "silver", "gold"),
             person_table = c(mkt, mkt + off, gt, 100 * tiers / sum(tiers)),
             market_fn = unname(e_mk[c("marketplace", "individual_market", "marketplace_gt400", "bronze", "silver", "gold")]))
}
recon <- rbind(chk("base", mk_base), chk("scen", mk_scen))
recon[, rel_diff := mapply(rel, person_table, market_fn)]
print(recon, digits = 12)
stopifnot(all(recon$rel_diff <= 1e-9))
held <- proj_held(bc$S, bc$F)

fwrite(pl, file.path(out, "person_level_2026.csv"))
fwrite(recon, file.path(out, "reconciliation.csv"))
fwrite(rbind(data.table(arm = "base_current_law", t(mk_base)), data.table(arm = "scen_enhanced", t(mk_scen))), file.path(out, "market_totals.csv"))
fwrite(data.table(item = c("held_constant_marketplace_u65_m", "modeled_marketplace_base_m", "modeled_marketplace_scen_m",
                           "modeled_persons_rows", "config_sha256", "base_file"),
                  value = c(held[["MKT"]], mk_base[["marketplace"]], mk_scen[["marketplace"]], nrow(pl),
                            strsplit(readLines(hash_file), " ")[[1]][1], prm$base_file)),
       file.path(out, "run_meta.csv"))
fwrite(data.table(step = c("calibrate_baseline", "solve_premiums", "total_incl_load"),
                  seconds = c(as.numeric(difftime(t1, t0, units = "secs")), as.numeric(difftime(t2, t1, units = "secs")),
                              as.numeric(difftime(Sys.time(), t0, units = "secs")))), file.path(out, "runtime.csv"))
message(sprintf("Modeled marketplace: base %.4fM, scen %.4fM; held-constant MKT (u65) %.4fM", mk_base[["marketplace"]], mk_scen[["marketplace"]], held[["MKT"]]))
message("Rows: ", nrow(pl), "; total seconds ", round(as.numeric(difftime(Sys.time(), t0, units = "secs"))))
