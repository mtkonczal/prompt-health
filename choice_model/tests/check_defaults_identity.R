# =============================================================================
# check_defaults_identity.R
# Checks that shared model code leaves a configuration bit-identical to either:
#   (a) a golden output fixture (fast default; zero git dependency):
#         Rscript choice_model/tests/check_defaults_identity.R --fixture=<path.rds> <config>
#   (b) a live reference copy of choice_model/R (e.g. choice_model/tests/reference/a6a3986/R):
#         Rscript choice_model/tests/check_defaults_identity.R <ref_R_dir> <config> [--write-fixture=<path.rds>]
#   (c) a NEW baseline with no reference (D72 only; writes the fixture from this code, compares nothing):
#         Rscript choice_model/tests/check_defaults_identity.R none d72 --write-fixture=<path.rds>
# config:
#   legacy  - this code with cm_params(preset = "p2") vs the reference/fixture
#   new     - this code with cm_params(preset = "s14") (frozen since D72; the default before it) vs the reference/fixture
#   d72     - this code with cm_params(preset = "d72") (the default since D72) vs its fixture (fixtures/defaults_d72.rds)
# Compares eval_both (choice probabilities, pool ratio R) at current law and
# enhanced credits, factors 1 and 0.95.
# =============================================================================
suppressPackageStartupMessages(library(data.table))
data.table::setDTthreads(1L)
args <- commandArgs(trailingOnly = TRUE)
opts <- args[startsWith(args, "--")]
pos  <- args[!startsWith(args, "--")]
opt <- function(k, d = NULL) { h <- opts[startsWith(opts, paste0("--", k, "="))]; if (length(h)) sub("^[^=]*=", "", h[1]) else d }
fixture_in  <- opt("fixture", NULL)
fixture_out <- opt("write-fixture", NULL)
if (!is.null(fixture_in)) {
  config <- pos[1]; ref_dir <- NULL
} else {
  ref_dir <- pos[1]; config <- pos[2]
}
root <- normalizePath(".")

mat_md5 <- function(x) {
  tf <- tempfile(fileext = ".bin")
  on.exit(unlink(tf), add = TRUE)
  bytes <- serialize(x, NULL, version = 3)
  # Format 3 records the native encoding even for these numeric matrices.
  encoding_length <- readBin(bytes[15:18], integer(), size = 4L, endian = "big")
  utf8_header <- c(writeBin(5L, raw(), size = 4L, endian = "big"), charToRaw("UTF-8"))
  writeBin(c(bytes[1:14], utf8_header, bytes[seq.int(19L + encoding_length, length(bytes))]), tf)
  unname(tools::md5sum(tf))
}
make_fingerprint <- function(res) {
  fp <- list(prm = res$prm, cases = list())
  for (k in setdiff(names(res), "prm")) {
    fp$cases[[k]] <- list(
      R = res[[k]]$R,
      sP_dim = dim(res[[k]]$sP), sP_md5 = mat_md5(res[[k]]$sP),
      fP_dim = dim(res[[k]]$fP), fP_md5 = mat_md5(res[[k]]$fP)
    )
  }
  fp
}
# preset: NULL = the reference constructor, configured by `env`; otherwise cm_params(preset = ...), with every HISIM_* unset.
run_with <- function(rdir, env, preset = NULL) {
  hv <- grep("^HISIM_", names(Sys.getenv()), value = TRUE)   # any HISIM_* already in the shell: unset for the run, restored after
  saved <- Sys.getenv(unique(c(hv, names(env))), unset = NA, names = TRUE)
  if (length(hv)) Sys.unsetenv(hv)
  if (length(env)) do.call(Sys.setenv, as.list(env))
  on.exit({ Sys.unsetenv(names(saved)); ks <- saved[!is.na(saved)]; if (length(ks)) do.call(Sys.setenv, as.list(ks)) })
  e <- new.env()
  for (f in sort(list.files(rdir, pattern = "^[0-9].*[.]R$", full.names = TRUE))) sys.source(f, envir = e)
  e$.preset <- preset
  with(e, {
    prm <- if (is.null(.preset)) cm_params() else cm_params(preset = .preset); sch <- applicable_pct_schedules()
    p <- readRDS(cm_base_file(root))
    plans <- build_plan_designs(p, prm)
    S <- setup_singles(p, prm, sch$current_law_2026, plans)
    F <- setup_families(p, prm, sch$current_law_2026, plans)
    out <- list(prm = prm[c("beta", "un_debt_theta", "offer_kappa", "silver_load", "real_plans", "spend_scale")])
    for (sc in c("current_law_2026", "enhanced")) for (phi in c(1, 0.95)) {
      r <- eval_both(S, F, prm, sch[[sc]], phi)
      out[[sprintf("%s_%g", sc, phi)]] <- list(R = r$R, sP = r$sP, fP = r$fP)
    }
    out
  })
}
stopifnot(config %in% c("legacy", "new", "d72"))
preset_cfg <- switch(config, legacy = "p2", new = "s14", d72 = "d72")
a <- run_with(file.path(root, "choice_model/R"), character(0), preset = preset_cfg)
if (is.null(fixture_in) && identical(ref_dir, "none")) {   # (c) new baseline: only for d72, only with --write-fixture
  if (config != "d72" || is.null(fixture_out)) stop("ref_dir \"none\" is only for writing the d72 baseline fixture (--write-fixture).", call. = FALSE)
  dir.create(dirname(fixture_out), recursive = TRUE, showWarnings = FALSE)
  saveRDS(make_fingerprint(a), fixture_out)
  cat(sprintf("Wrote NEW baseline fixture (no reference comparison): %s\nprm: %s\n", fixture_out, paste(names(a$prm), unlist(a$prm), collapse = ", ")))
  for (k in setdiff(names(a), "prm")) cat(sprintf("%-22s R %.10f\n", k, a[[k]]$R))
  quit(save = "no", status = 0L)
}
if (is.null(fixture_in) && config == "d72") stop("config d72 has no reference code; use --fixture=<defaults_d72.rds>.", call. = FALSE)

if (!is.null(fixture_in)) {
  if (!file.exists(fixture_in)) stop("Fixture not found: ", fixture_in, call. = FALSE)
  fx <- readRDS(fixture_in)
  cur <- make_fingerprint(a)
  cat(sprintf("Config %s (vs golden fixture %s)\nthis code: %s\nfixture:   %s\n", config, fixture_in,
              paste(names(cur$prm), unlist(cur$prm), collapse = ", "),
              paste(names(fx$prm), unlist(fx$prm), collapse = ", ")))
  ok <- identical(cur$prm, fx$prm)
  for (k in names(fx$cases)) {
    c1 <- cur$cases[[k]]; c0 <- fx$cases[[k]]
    dR <- abs(c1$R - c0$R)
    s_ok <- identical(c1$sP_dim, c0$sP_dim) && identical(c1$sP_md5, c0$sP_md5)
    f_ok <- identical(c1$fP_dim, c0$fP_dim) && identical(c1$fP_md5, c0$fP_md5)
    cat(sprintf("%-22s |dR| %.3e  sP_md5 %s  fP_md5 %s\n", k, dR,
                if (s_ok) "MATCH" else "DIFF", if (f_ok) "MATCH" else "DIFF"))
    ok <- ok && dR == 0 && s_ok && f_ok
  }
  cat(if (ok) "IDENTICAL\n" else "DIFFERENT\n")
  quit(save = "no", status = if (ok) 0L else 1L)
}

# Live comparison against <ref_R_dir>
ref_probe <- new.env()
sys.source(file.path(ref_dir, "00_params.R"), envir = ref_probe)
ref_has_preset <- "preset" %in% names(formals(ref_probe$cm_params))
if (ref_has_preset) {
  b <- run_with(ref_dir, character(0), preset = preset_cfg)
} else if (config == "new") {
  # The aa74f84 reference code's defaults are P2; give it the new beta and theta.
  Sys.setenv(HISIM_REAL_PLANS = "1", HISIM_SILVER_LOAD = "1")
  e <- new.env()
  for (f in sort(list.files(ref_dir, pattern = "^[0-9].*[.]R$", full.names = TRUE))) sys.source(f, envir = e)
  b <- with(e, {
    prm <- cm_params(); prm$beta <- a$prm$beta; prm$un_debt_theta <- a$prm$un_debt_theta
    sch <- applicable_pct_schedules(); p <- readRDS(cm_base_file(root)); plans <- build_plan_designs(p, prm)
    S <- setup_singles(p, prm, sch$current_law_2026, plans); F <- setup_families(p, prm, sch$current_law_2026, plans)
    out <- list(prm = prm[c("beta", "un_debt_theta", "offer_kappa", "silver_load", "real_plans", "spend_scale")])
    for (sc in c("current_law_2026", "enhanced")) for (phi in c(1, 0.95)) {
      r <- eval_both(S, F, prm, sch[[sc]], phi)
      out[[sprintf("%s_%g", sc, phi)]] <- list(R = r$R, sP = r$sP, fP = r$fP)
    }
    out
  })
} else {
  b <- run_with(ref_dir, c(HISIM_DEFAULTS = "p2"))
}
cat(sprintf("Config %s\nthis code: %s\nreference: %s\n", config, paste(names(a$prm), unlist(a$prm), collapse = ", "),
            paste(names(b$prm), unlist(b$prm), collapse = ", ")))
ok <- TRUE
for (k in setdiff(names(a), "prm")) {
  dR <- abs(a[[k]]$R - b[[k]]$R); dS <- max(abs(a[[k]]$sP - b[[k]]$sP)); dF <- max(abs(a[[k]]$fP - b[[k]]$fP))
  cat(sprintf("%-22s |dR| %.3e  max|dP| singles %.3e families %.3e\n", k, dR, dS, dF))
  ok <- ok && dR == 0 && dS == 0 && dF == 0
}
if (!is.null(fixture_out)) {
  if (!ok) stop("Refusing to write golden fixture: live comparison was DIFFERENT.", call. = FALSE)
  dir.create(dirname(fixture_out), recursive = TRUE, showWarnings = FALSE)
  saveRDS(make_fingerprint(a), fixture_out)
  cat(sprintf("Wrote golden fixture: %s\n", fixture_out))
}
cat(if (ok) "IDENTICAL\n" else "DIFFERENT\n")
quit(save = "no", status = if (ok) 0L else 1L)
