#!/bin/bash
# =============================================================================
# run_fast_tests.sh: fast unit & accounting test suite (<30s).
# Run from repository root after code edits:
#   bash choice_model/ops/run_fast_tests.sh
# =============================================================================
set -u
[ -f choice_model/R/00_params.R ] || { echo "run from the repository root"; exit 2; }
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1

TESTS=(
  test_params
  test_core
  test_log_cv_wtp
  test_fam_pub_fix
  test_rebaseline_foundation
  test_transition
  test_generosity
  test_generosity_csr
  test_grid_schedules
  test_hom_key
  test_path_ledger
  test_proj_align_delta
  test_p5_fmap100
  test_oep_trim_realloc
  test_age_beta
  test_v03_plumbing
  test_v035_plumbing
  test_v0310_plumbing
  test_projection_seams
  test_joint_solver
  test_v0315_switches
  test_mandate
  test_m4a_assign test_m4a_plan test_m4a_choice test_m4a_firms
)

t0=$(date +%s)
failed=0
for t in "${TESTS[@]}"; do
  s=$(date +%s)
  out=$(Rscript "choice_model/tests/$t.R" 2>&1)
  rc=$?
  e=$(( $(date +%s) - s ))
  if [ "$rc" -eq 0 ]; then
    printf "PASS  %-28s (%ds)\n" "$t" "$e"
  else
    printf "FAIL  %-28s (%ds, exit %d)\n" "$t" "$e" "$rc"
    echo "$out" | tail -n 15
    failed=1
  fi
done
total=$(( $(date +%s) - t0 ))
echo "---"
echo "Fast suite finished in ${total}s (failed=${failed})"
exit "$failed"
