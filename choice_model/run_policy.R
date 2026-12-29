# =============================================================================
# run_policy.R: score one or more policies for 2026, in 2026 dollars. Run from the top folder.
#   OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript choice_model/run_policy.R --policy=choice_act
#   --list               show the policies and stop
#   --policy=a,b         one or more of them
#   --employers=NAME     fixed, full, temporary, or year1 to year10 (default: each policy's own; meanings in R/40_policies.R)
#   --options=rho=0,...  the policy's own options: rho and lambda (public_option, choice_act), share (mandate), design (medicare_buyin), case (medikids),
#                        school, household_income, snap, indian_health, frailty, caregivers, child_rule, paperwork, paperwork_rate, credit_bar (work_requirements)
#   --out=FILE.csv       also save the table
# Calibrating takes about a minute, then most policies take 1 to 3 minutes. Needs about 5 GB of memory.
# Ten-year paths: run_projection.R. Medicare for America: policies/m4a_stage1.R to m4a_stage6.R.
# =============================================================================
if (!file.exists("choice_model/settings.R")) stop("Run this from the top folder of the repository.", call. = FALSE)
suppressPackageStartupMessages(library(data.table)); data.table::setDTthreads(1L)
for (f in sort(list.files("choice_model/R", pattern = "^[0-9].*[.]R$", full.names = TRUE))) source(f)
args <- commandArgs(TRUE)
opt <- function(k) { h <- args[startsWith(args, paste0("--", k, "="))]; if (length(h)) sub("^[^=]*=", "", h[1]) }
known <- policy_list()
if (length(bad <- grep("^--(list$|(policy|employers|options|out)=)", args, value = TRUE, invert = TRUE))) stop("Unknown argument: ", bad[1], call. = FALSE)
if ("--list" %in% args || is.null(opt("policy"))) {
  print(data.table(policy = names(known), what = vapply(known, `[[`, "", "label"), status = vapply(known, `[[`, "", "status"), employers = vapply(known, `[[`, "", "employers")))
  quit(save = "no")
}
ids <- unique(strsplit(opt("policy"), ",")[[1]])
if (!length(ids) || !all(nzchar(ids))) stop("--policy needs at least one name. Known: ", paste(names(known), collapse = ", "), call. = FALSE)
if (length(bad <- setdiff(ids, names(known)))) stop("Unknown policy: ", paste(bad, collapse = ", "), ". Known: ", paste(names(known), collapse = ", "), call. = FALSE)
if (!is.null(opt("employers"))) invisible(policy_offer_mode(opt("employers")))
extra <- list()
if (!is.null(opt("options"))) {
  if (length(ids) > 1) stop("--options works with one policy at a time.", call. = FALSE)
  kv <- strsplit(strsplit(opt("options"), ",")[[1]], "=", fixed = TRUE); if (any(lengths(kv) != 2L)) stop("--options expects name=value,name=value.", call. = FALSE)
  extra <- stats::setNames(lapply(kv, function(z) utils::type.convert(z[2], as.is = TRUE)), vapply(kv, `[`, "", 1))
  if (anyDuplicated(names(extra))) stop("--options gives ", names(extra)[duplicated(names(extra))][1], " more than once.", call. = FALSE)
  ok_names <- names(formals(if (is.null(known[[ids]]$run)) known[[ids]]$spec else known[[ids]]$options))
  if (length(bad <- setdiff(names(extra), setdiff(ok_names, c("sch", "bc", "employers"))))) stop(ids, " has no option named ", bad[1], ".", call. = FALSE)
}
if (!is.null(opt("out")) && !dir.exists(dirname(opt("out")))) stop("Folder not found: ", dirname(opt("out")), call. = FALSE)

cat("Calibrating the 2026 baseline\n"); bc <- policy_base(); rows <- list()
for (id in ids) {
  cat("Scoring", id, "\n"); r <- do.call(run_policy, c(list(bc, id, opt("employers")), extra))$row
  if (!r$converged || abs(r$coverage_sum_check) > 1e-6) warning(id, ": the solution didn't settle or coverage changes don't add up. Don't use this row.", call. = FALSE, immediate. = TRUE)
  rows[[id]] <- r; if (!is.null(opt("out"))) fwrite(rbindlist(rows), opt("out"))
}
out <- rbindlist(rows)
cat("\nChanges from current law, 2026. People in millions, dollars in billions.\n")
print(out[, .(policy, status, employers, insured = round(insured_m, 2), employer = round(employer_m, 2), medicaid = round(medicaid_m, 2), marketplace = round(marketplace_m, 2),
              other = round(other_nongroup_m, 2), benchmark_pct = round(benchmark_pct, 1), net_federal = round(net_federal_b, 1))])
if (any(out$status != "citable")) cat("Policies marked draft or under review are not for citing.\n")
