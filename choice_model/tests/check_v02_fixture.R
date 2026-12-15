# =============================================================================
# check_v02_fixture.R: the single v0.2 regression fixture for calibration L (D78; roadmap Step 3; L config under D89).
#   Compare (gate):  Rscript choice_model/tests/check_v02_fixture.R
#   Write:           Rscript choice_model/tests/check_v02_fixture.R --write --decision=V8    (v0.2.1 log row V8 authorizes the L fixture)
#   Test:            Rscript choice_model/tests/check_v02_fixture.R --dry
#     Writing needs a clean tree for the model code, Tier 1 harness and L config, a decision id recorded in DECISIONS.md,
#     and no existing fixture (replacement is an owner decision under D78: delete the old file deliberately first).
# The fingerprint pins, for choice_model/config/v02_literature.R on the current code:
#   1. the config SHA-256 and the resolved parameter values (every field present at lock; new fields are listed, and
#      output identity decides whether they matter);
#   2. production code path (R gnl_probs): the 2026 baseline calibration (base probabilities, R, family shifters) and
#      eval_both at current law and enhanced credits, premium factors 1 and 0.95; the 2027 statutory-drift projection
#      baseline (Marketplace and individual-market stock), which exercises proj_* and solve_premiums;
#   3. Tier 1 path (Rcpp GNL kernel, as in the D82a and D89 fits): the registered Tier 1 moment vector at L.
# Equality is exact. Hashes mask the serialization header (encoding and writer R version) so they are locale and
# R-version independent; readable summaries are stored so a DIFF reports the size of every difference.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
args <- commandArgs(TRUE)
write_mode <- "--write" %in% args
decision <- sub("^--decision=", "", grep("^--decision=[DVW][0-9]+$", args, value = TRUE))
fixture <- "choice_model/tests/fixtures_v02/L/fingerprint.rds"   # not tests/fixtures: that is a symlink into the v0.1.10 archive
config <- "choice_model/config/v02_literature.R"
stopifnot(system2("shasum", c("-a", "256", "-c", "choice_model/config/v02_literature.sha256"), stdout = FALSE) == 0L)
config_sha <- strsplit(readLines("choice_model/config/v02_literature.sha256"), " +")[[1]][1]
code_files <- c(sort(Sys.glob("choice_model/R/*.R")), sort(Sys.glob("choice_model/validation_v2/tier1_*.R")),
                "choice_model/validation_v2/tier1_gnl.cpp")
code_digest <- substr(system(paste("cat", paste(shQuote(code_files), collapse = " "), "| shasum -a 256"), intern = TRUE), 1, 64)
for (f in sort(list.files("choice_model/R", "^[0-9].*[.]R$", full.names = TRUE))) source(f)
for (f in c("tier1_household.R", "tier1_offer_crosswalk.R", "tier1_offer_experiment.R",
            "tier1_diagnostic_helpers.R", "tier1_gnl.R", "tier1_v025.R")) source(file.path("choice_model", "validation_v2", f))

obj_md5 <- function(x) {   # serialize, drop the 18-byte-plus-encoding header (format, R versions, native encoding)
  tf <- tempfile(fileext = ".bin"); on.exit(unlink(tf), add = TRUE)
  bytes <- serialize(x, NULL, version = 3)
  encoding_length <- readBin(bytes[15:18], integer(), size = 4L, endian = "big")
  writeBin(bytes[seq.int(19L + encoding_length, length(bytes))], tf)
  unname(tools::md5sum(tf))
}
wsum <- function(P, w) colSums(P * w)   # weighted column sums: readable summary of a probability matrix

prm <- cm_params_from_config(config)
people <- readRDS(cm_base_file(file = prm$base_file))
plans <- build_plan_designs(people, prm)
firms <- readRDS(prm$synthetic_firms_file)
sch <- applicable_pct_schedules()
cl26 <- sch$current_law_2026

# ---- 2. production path (R gnl_probs) ----
bc <- calibrate_baseline(people, prm, cl26, plans)
sw <- bc$S$d$wgt; fw <- bc$F$fam$hiu$W
summ <- function(r) list(R = r$R, sP_dim = dim(r$sP), sP_md5 = obj_md5(r$sP), sP_sum = wsum(r$sP, sw),
                         fP_dim = dim(r$fP), fP_md5 = obj_md5(r$fP), fP_sum = if (length(fw) == nrow(r$fP)) wsum(r$fP, fw) else colSums(r$fP))
# data.table fields carry an .internal.selfref pointer that never compares identical after readRDS: store plain data.frames.
plain <- function(p) lapply(p, function(v) if (data.table::is.data.table(v)) as.data.frame(v) else v)
fp <- list(config_sha256 = config_sha, prm = plain(prm[order(names(prm), method = "radix")]),
           base = c(summ(bc$base_eval), list(fshift_md5 = obj_md5(bc$F$cal$shift))), cases = list())
for (sc in c("current_law_2026", "enhanced")) for (phi in c(1, 0.95)) {
  fp$cases[[sprintf("%s_%g", sc, phi)]] <- summ(eval_both(bc$S, bc$F, prm, sch[[sc]], phi))
}
ix <- proj_indices()[year == 2027L]
inp <- proj_inputs(people, prm, sch, ix, proj_pop_ratios())
yr <- proj_build(inp, bc$S, bc$F)
p27 <- inp$prm; p27$pov_scale <- 1 / inp$ix$k
before <- proj_baseline(2027L, yr$S, yr$F, p27, inp$sched$current_law, bc$R0, bc$b0)
enr <- proj_modeled(before) + proj_held(yr$S, yr$F)[c("ESI", "MCD", "MKT", "OFF", "UN")]
fp$proj_2027 <- enr

# ---- 3. Tier 1 path (Rcpp kernel, as the fits) ----
stopifnot(tier1_enable_gnl_kernel())
bk <- calibrate_baseline(people, prm, cl26, plans)
spec <- fread("choice_model/validation_v2/tier1_target_spec.csv")
age <- spec[startsWith(moment, "tebaldi_") & !is.na(baseline_enrollment)]
age_w <- setNames(age$baseline_enrollment, age$moment)
m <- tier1_household_moments(bk$S, bk$F, prm, cl26, bk$base_eval)
young <- names(age_w)[1:2]; old <- names(age_w)[4:5]   # same aggregate as 01/13 (with_aggregate)
m <- c(m, tebaldi_overall = weighted.mean(m[names(age_w)], age_w),
       tebaldi_age_gradient = abs(weighted.mean(m[young], age_w[young])) - abs(weighted.mean(m[old], age_w[old])))
crosswalk <- tier1_offer_crosswalk("data/raw/susb_2022_2026-12-09/enterprise_sizes.txt")
k <- setNames(unname(prm$offer_kappa_size[c("lt25", "s100_999", "s1000p")]), c("kappa_lt100", "kappa_100_999", "kappa_1000p"))
off <- tier1_offer_moments(tier1_firm_signal(people, bk$S, bk$F, prm, cl26, firms), k, firms, crosswalk)
fp$tier1 <- c(m, off, worker_esi_takeup = worker_takeup(bk$S, bk$F, bk$base_eval, bk$prm))
# v0.2.5 (docs/v025_decisions.md): with age knots set, also pin the v0.2.5 Tier 1 vector (Tebaldi seven bins + CommCare,
# 2026 CPI-U) that the fit minimized.
if (!is.null(prm$beta_age_knots)) fp$tier1_v025 <- v025_moments(bk$S, bk$F, prm, cl26, bk$base_eval)

if ("--dry" %in% args) {   # compute and print only (testing the script before the tree is clean)
  saveRDS(fp, file.path(tempdir(), "fingerprint_dry.rds"))
  str(fp[c("config_sha256", "base", "proj_2027")], max.level = 2)
  print(fp$tier1, digits = 15)
  quit(save = "no", status = 0L)
}
if (write_mode) {
  # v0.2.1 (docs/v021_decisions.md V8): DECISIONS.md was removed in 01384a3; the decision id must be a row of the v0.2.1 log,
  # and the fixture is written only from the state the v0.2.1 refit selected.
  # v0.2.5: the decision id may be a row of docs/v025_decisions.md, and with age knots the fixture is written only from the
  # state the v0.2.5 seven-knot fit selected (results/validation_v2/v025_fit/knots/moments_table.csv).
  logs <- c("docs/v021_decisions.md", "docs/v025_decisions.md")
  stopifnot(length(decision) == 1L, any(startsWith(unlist(lapply(logs[file.exists(logs)], readLines)), paste0("| ", decision, " |"))),
            !file.exists(fixture),
            !length(system2("git", c("status", "--porcelain", "--", code_files, config, "choice_model/config/v02_literature.sha256"), stdout = TRUE)))
  if (is.null(prm$beta_age_knots)) {
    ref <- fread("results/validation_v2/v021_refit/tier1_elasticities.csv")
    ref <- setNames(ref$value, ref$moment)[intersect(names(fp$tier1), ref$moment)]
    stopifnot(max(abs(fp$tier1[names(ref)] - ref)) < 1e-8)   # written only from the state the v0.2.1 refit selected
  } else {
    ref <- fread("results/validation_v2/v025_fit/knots/moments_table.csv")
    stopifnot(max(abs(fp$tier1_v025[ref$moment] - ref$full_baseline)) < 1e-8)
  }
  fp$provenance <- list(decision = decision, written = format(Sys.time(), tz = "UTC", usetz = TRUE),
                        git_head = system2("git", c("rev-parse", "HEAD"), stdout = TRUE), code_digest = code_digest,
                        r = R.version.string, rcpp = as.character(utils::packageVersion("Rcpp")),
                        platform = R.version$platform, blas = extSoftVersion()[["BLAS"]], lapack = La_version())
  dir.create(dirname(fixture), recursive = TRUE, showWarnings = FALSE)
  saveRDS(fp, fixture)
  cat(sprintf("Wrote v0.2 L fixture %s under %s (config %s, HEAD %s)\n", fixture, decision, config_sha, fp$provenance$git_head))
  print(fp$tier1, digits = 15); print(fp$proj_2027, digits = 15)
  quit(save = "no", status = 0L)
}

fx <- readRDS(fixture)
cat(sprintf("Fixture %s (%s, HEAD %s); current code digest %s\n", fixture, fx$provenance$decision,
            substr(fx$provenance$git_head, 1, 7), substr(code_digest, 1, 12)))
new_fields <- setdiff(names(fp$prm), names(fx$prm))
if (length(new_fields)) cat("New parameter fields (not pinned):", paste(new_fields, collapse = ", "), "\n")
maxdiff <- function(a, b) {
  a <- unlist(a); b <- unlist(b)
  num <- vapply(a, is.numeric, logical(1))
  if (!identical(names(a), names(b))) return(Inf)
  if (!all(num)) return(if (identical(a, b)) 0 else Inf)
  max(abs(a - b))
}
ok <- c(config = identical(fp$config_sha256, fx$config_sha256),
        prm = identical(fp$prm[names(fx$prm)], fx$prm),
        base = identical(fp$base, fx$base), cases = identical(fp$cases, fx$cases),
        proj_2027 = identical(fp$proj_2027, fx$proj_2027), tier1 = identical(fp$tier1, fx$tier1),
        tier1_v025 = identical(fp$tier1_v025, fx$tier1_v025))
for (n in names(ok)) {
  extra <- ""
  if (!ok[[n]] && n == "prm") extra <- paste("fields:", paste(names(fx$prm)[!mapply(identical, fp$prm[names(fx$prm)], fx$prm)], collapse = ", "))
  if (!ok[[n]] && n %in% c("base", "cases", "proj_2027", "tier1", "tier1_v025")) {
    strip <- function(x) rapply(x, function(v) if (is.character(v)) NULL else v, how = "list")
    extra <- sprintf("max |diff| of readable values %.3e", suppressWarnings(maxdiff(strip(fp[[n]]), strip(fx[[n]]))))
  }
  cat(sprintf("%-9s %s %s\n", n, if (ok[[n]]) "MATCH" else "DIFF", extra))
}
cat(if (all(ok)) "IDENTICAL\n" else "DIFFERENT\n")
quit(save = "no", status = if (all(ok)) 0L else 1L)
