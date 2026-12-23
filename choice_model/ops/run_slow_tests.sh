#!/bin/bash
# =============================================================================
# run_slow_tests.sh: on-demand end-to-end policy, ledger, and v0.2 fixture checks.
# Run from repository root (optionally pass specific test names as arguments):
#   bash choice_model/ops/run_slow_tests.sh [test_name ...]
# =============================================================================
set -u
[ -f choice_model/R/00_params.R ] || { echo "run from the repository root"; exit 2; }
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1

DEFAULT_TESTS=(
  check_v02_fixture
  test_ledger
  test_scenario_state
  test_d88_hold
  test_pl119_switches
  test_eo_registry
  test_mbi_v02
  test_po_v02
  test_po_enhanced
  test_medikids_v02
  test_step6_wave2
  test_age_beta_flat
  test_projection_seams_full
)

if [ "$#" -gt 0 ]; then
  TESTS=("$@")
else
  TESTS=("${DEFAULT_TESTS[@]}")
fi

t0=$(date +%s)
failed=0
for t in "${TESTS[@]}"; do
  s=$(date +%s)
  echo "[$(date +%H:%M:%S)] START $t"
  if Rscript "choice_model/tests/$t.R"; then
    e=$(( $(date +%s) - s ))
    printf "[%s] PASS  %-28s (%dm%02ds)\n" "$(date +%H:%M:%S)" "$t" $((e/60)) $((e%60))
  else
    rc=$?
    e=$(( $(date +%s) - s ))
    printf "[%s] FAIL  %-28s (%dm%02ds, exit %d)\n" "$(date +%H:%M:%S)" "$t" $((e/60)) $((e%60)) "$rc"
    failed=1
  fi
done
total=$(( $(date +%s) - t0 ))
echo "---"
echo "Slow suite finished in ${total}s (failed=${failed})"
exit "$failed"
