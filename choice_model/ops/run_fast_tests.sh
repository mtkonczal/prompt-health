#!/bin/bash
# run_fast_tests.sh: rules and arithmetic, mostly on small made-up data, four tests at a time (about 10 seconds). Run after every code edit.
# A test that needs files you don't have says what it skipped. That's normal with only the three population files.
#   bash choice_model/ops/run_fast_tests.sh [test_name ...]
[ -f choice_model/settings.R ] || { echo "Run this from the top folder of the repository."; exit 2; }
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
TESTS=(settings core input_guards frozen_forecasts price_sensitivity family_choices family_public_coverage employer_offers willingness_to_pay tax_revenue solvers projection_seams projection_alignment
  medicare_buyin_rules mandate grid_schedules medikids_federal_share marketplace_targets m4a_assign m4a_plan m4a_choice m4a_firms couple_premiums immigrant_shares)
[ "$#" -gt 0 ] && TESTS=("${@#test_}")
run_one() {
  if out=$(Rscript "choice_model/tests/test_$1.R" 2>&1); then echo "PASS  $1$(echo "$out" | sed -n 's/^skipped: \(.*\)/  (skipped: \1)/p' | head -n 1)"; else printf 'FAIL  %s\n%s\n' "$1" "$(echo "$out" | tail -n 15)"; exit 1; fi
}
export -f run_one
SECONDS=0
if printf '%s\n' "${TESTS[@]}" | xargs -P 4 -I{} bash -c 'run_one "$1"' _ {}; then echo "All ${#TESTS[@]} fast tests passed (${SECONDS}s)."; else echo "Some fast tests FAILED (${SECONDS}s)."; exit 1; fi
