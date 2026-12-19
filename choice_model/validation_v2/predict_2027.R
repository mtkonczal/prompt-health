# D81 frozen forecast. This script reads projection inputs and no 2027 outcomes.
# After D89 the committed config is new L; the frozen forecasts came from old L (config at ccbdbc5, D87 flags off).
library(data.table)
setDTthreads(1L)
# --calibration A (D85; calibration_a_decisions.md): A's config, hash and preregistration join the firewall. Default: L.
args <- commandArgs(TRUE)
if ("--calibration=A" %in% args) stop("Calibration A was retired (v0.2.2) and its config removed; v0.2.5 removed the option.")
use_a <- FALSE
args <- setdiff(args, "--calibration=A")
cfg_arg <- grep("^--config=", args, value = TRUE)
config <- if (length(cfg_arg)) sub("^--config=", "", cfg_arg[1]) else "choice_model/config/v02_literature.R"
args <- setdiff(args, cfg_arg)
digest <- sub("[.]R$", ".sha256", config)
docs <- file.path("docs/research/preregistrations", c("prospective_2027_decisions.md", "prospective_2027_expectations.md",
                                                    if (use_a) c("calibration_a_decisions.md", "calibration_a_expectations.md")))
frozen <- c(config, digest, docs)
stopifnot(length(args) == 1L, all(file.exists(frozen)),
          setequal(frozen, system2("git", c("ls-files", "--", frozen), stdout = TRUE)),
          !length(system2("git", c("status", "--porcelain", "--", frozen), stdout = TRUE)),
          system2("shasum", c("-a", "256", "-c", digest), stdout = FALSE) == 0L,
          !use_a || startsWith(readLines(digest), "33be5f26b6d0c9e5a3c0b198bbcb55748a909c9a1ff6df4cbdd40b3cc2c34235"))   # A hash registered in calibration_a_decisions.md Addendum 1
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
source("choice_model/validation_v2/tier1_gnl.R")
stopifnot(tier1_enable_gnl_kernel())

states <- c("NE", "MT", "IA")
prm <- cm_params_from_config(config, ptc_bar_71301_from = 2027L)
p26 <- readRDS(cm_base_file(file = prm$base_file))
p26[, ptc_bar_71301 := cm_ptc_bar_71301(p26, prm)]
schedules <- applicable_pct_schedules()
cl26 <- schedules$current_law_2026
bc <- calibrate_baseline(p26, prm, cl26)
ix <- proj_indices()[year == 2027L]
inp <- proj_inputs(p26, prm, schedules, ix, proj_pop_ratios())
year <- proj_build(inp, bc$S, bc$F)
p27 <- inp$prm
p27$pov_scale <- 1 / inp$ix$k
cl27 <- inp$sched$current_law
before <- proj_baseline(2027L, year$S, year$F, p27, cl27, bc$R0, bc$b0)
held <- proj_held(year$S, year$F)
enrollment <- proj_modeled(before) + held[c("ESI", "MCD", "MKT", "OFF", "UN")]
# Addendum 1 (December 11, 2026): the model's 2026 levels in the same universe (modeled plus held-constant, under 65), from the
# unaligned 2026 base calibration, so the registered same-month direction (2026 to 2027) can be graded.
base26 <- proj_baseline(2026L, bc$S, bc$F, bc$prm, cl26, bc$R0, bc$b0)
enrollment26 <- proj_modeled(base26) + proj_held(bc$S, bc$F)[c("ESI", "MCD", "MKT", "OFF", "UN")]

# Keep the projected baseline shifters and switch only work-requirement
# eligibility. The static effect assumes full exposure for the early states.
baseline <- list(S = year$S, F = year$F, p_base = inp$p, plans = year$plans,
                 prm = p27, sched_base = cl27, donor = p2_donor_cells(year$S, year$F, p27))
switch <- p3_switch_b(states)
scenario <- build_scenario_state(baseline, elig_modifier = switch)
after <- solve_premiums(scenario$S, scenario$F, p27, cl27, bc$R0, b0 = bc$b0, verbose = FALSE)
state_ids <- p3_state_fips()[states]
adult <- inp$p[p3_applicable_adult(inp$p) & GESTFIPS %in% state_ids, .(pid, GESTFIPS)]
adult_mcd <- function(S, F, e) {
  s <- data.table(pid = S$d$pid, covered = S$d$wgt * e$sP[, "MCD"])
  m <- F$fam$mem[pid %in% adult$pid]
  public <- numeric(nrow(m))
  for (a in fm_alts) public <- public + e$fP[m$h, a] * (fm_member_cover(m, a) %in% c("D", "M"))
  f <- m[, .(pid, covered = wgt * public)]
  modeled <- merge(rbind(s, f), adult, by = "pid")
  stopifnot(!anyDuplicated(modeled$pid))
  modeled[, .(millions = sum(covered) / 1e6), by = GESTFIPS]
}
a <- adult_mcd(year$S, year$F, before)
b <- adult_mcd(scenario$S, scenario$F, after)
work <- merge(a, b, by = "GESTFIPS", suffixes = c("_base", "_scenario"))
stopifnot(nrow(work) == 3L, all(work$millions_base > 0))
work[, `:=`(state = names(state_ids)[match(GESTFIPS, state_ids)],
            metric = "MCD_applicable_adult_change", units = "million people",
            forecast = millions_scenario - millions_base,
            change_pct = 100 * (millions_scenario / millions_base - 1))]
result <- rbindlist(list(
  data.table(state = "US", metric = c("MKT", "MKT_plus_OFF"), units = "million people",
             forecast = c(enrollment[["MKT"]], enrollment[["MKT"]] + enrollment[["OFF"]])),
  data.table(state = "US", metric = c("MKT_2026_level", "MKT_plus_OFF_2026_level"), units = "million people",
             forecast = c(enrollment26[["MKT"]], enrollment26[["MKT"]] + enrollment26[["OFF"]])),
  work[, .(state, metric, units, forecast, millions_base, millions_scenario, change_pct)]), fill = TRUE)
stopifnot(all(is.finite(result$forecast)))
fwrite(result, args[1])
print(result)
