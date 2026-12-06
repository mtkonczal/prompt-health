# T3a decisive check (reviewer item 1): do imputed projected incomes LOWER an HIU's projected FPL below its head's annual FPL?
# Person file only, no model run. Approximation: HIU head = first member in build_families() order (hiu_member_type, -A_AGE, pid) among
# family HIUs (hiu_size >= 2), all members (held-constant members not removed; stated in the results).
Sys.setenv(P3_BLIND_SOURCE_ONLY = "1")
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/analysis/p3_blind_run.R")
root <- normalizePath("."); bf <- cm_base_file(root); prm <- p3_params("s14")
p0 <- readRDS(bf); base_h <- p0$medicaid_chip_elig_hisim %in% TRUE
for (sw in c("A", "B")) for (rule in c("cps_runrate", "donor_map")) {
  mod <- if (sw == "A") p3_switch_a() else p3_switch_b(procedural_ratio = 1)
  p <- cm_displaced_income(mod(data.table::copy(p0)), base_h, rule, prm)
  ix <- attr(p, "t3a")$rows
  p[, imp := FALSE][ix, imp := TRUE]
  f <- p[hiu_size >= 2]; data.table::setorder(f, hiu_id, hiu_member_type, -A_AGE, pid)
  hd <- f[!duplicated(hiu_id), .(hiu_id, head_fpl = pe_aca_magi_fpl_pct, head_imp = imp)]
  first <- f[!is.na(fpl_proj_mkt), .(hiu_fpl_proj = fpl_proj_mkt[1], first_imp = imp[1]), by = hiu_id]
  h <- merge(hd, first, by = "hiu_id", all.x = TRUE)
  hw <- f[, .(W = sum(wgt), n_imp = sum(imp)), by = hiu_id]; h <- merge(h, hw, by = "hiu_id")
  hi <- h[n_imp > 0]
  low <- hi[first_imp %in% TRUE & hiu_fpl_proj < head_fpl]
  cat(sprintf("Switch %s %-11s: imputed persons %d (%.2fM) | in family HIUs %d | HIUs with an imputed member %d (%.2fM persons) | head FPL >=100: %d HIUs (%.2fM) | >=200: %d (%.2fM) | imputed value sets HIU projected FPL BELOW head annual FPL: %d HIUs (%.2fM persons), of which head >=200: %d (%.2fM)\n",
      sw, rule, length(ix), sum(p$wgt[ix]) / 1e6, sum(f$imp), nrow(hi), sum(hi$W) / 1e6, hi[head_fpl >= 100, .N], hi[head_fpl >= 100, sum(W)] / 1e6,
      hi[head_fpl >= 200, .N], hi[head_fpl >= 200, sum(W)] / 1e6, nrow(low), sum(low$W) / 1e6, low[head_fpl >= 200, .N], low[head_fpl >= 200, sum(W)] / 1e6))
}
