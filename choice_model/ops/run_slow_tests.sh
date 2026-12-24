#!/bin/bash
# run_slow_tests.sh: rules checked on the real population file, two tests at a time. Needs data/ and about 10 GB of free memory.
#   bash choice_model/ops/run_slow_tests.sh [test_name ...]      JOBS=1 runs one at a time, in about 5 GB
# The calibrated 2026 baseline is built once and shared. To check the model's answers as well, run choice_model/tests/test_expected_answers.R.
[ -f choice_model/settings.R ] || { echo "Run this from the top folder of the repository."; exit 2; }
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
TESTS=(federal_ledger provider_prices_and_waivers eligibility_changes employer_composites family_public_coverage_scenario work_requirements child_eligibility
  law_2025_provisions law_2025_immigrant_credits scenario_reference_state age_coverage dual_coverage worker_premiums offer_groups flat_price_sensitivity
  projection_seams_2030 projection_benchmarks medicare_buyin medikids_rules medikids_employers medikids_family_choice medikids_family_accounts
  public_option public_option_employers public_option_report public_option_with_credits)
[ "$#" -gt 0 ] && TESTS=("${@#test_}")
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT; export WORK
SECONDS=0
if [ -z "$PROMPT_TEST_BASELINE" ]; then
  export PROMPT_TEST_BASELINE="$WORK/baseline.rds"; echo "Calibrating the 2026 baseline"
  Rscript -e 'source("choice_model/tests/helpers.R"); saveRDS(policy_base(), Sys.getenv("PROMPT_TEST_BASELINE"), compress = FALSE)' > "$WORK/baseline.log" 2>&1 || { tail -n 20 "$WORK/baseline.log"; exit 1; }
fi
run_one() {
  s=$SECONDS
  if Rscript "choice_model/tests/test_$1.R" > "$WORK/$1.log" 2>&1; then echo "PASS  $1 ($((SECONDS - s))s)"; else printf 'FAIL  %s\n%s\n' "$1" "$(tail -n 15 "$WORK/$1.log")"; exit 1; fi
}
export -f run_one
if printf '%s\n' "${TESTS[@]}" | xargs -P "${JOBS:-2}" -I{} bash -c 'run_one "$1"' _ {}; then echo "All ${#TESTS[@]} slow tests passed (${SECONDS}s)."; else echo "Some slow tests FAILED (${SECONDS}s)."; exit 1; fi
