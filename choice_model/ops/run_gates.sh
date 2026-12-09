#!/bin/bash
# =============================================================================
# run_gates.sh: the identity and test gates every default-OFF change has been merged under. One R process at a time, thread-pinned.
#   cd <repository root> && bash choice_model/ops/run_gates.sh [scratch_dir]
# Writes <scratch>/gate_logs/<step>.log, rc.txt and timing.txt; prints START/END with elapsed time per step.
# Zero git-history dependency:
#   - By default, ident_legacy, ident_new, and projid verify exact bit-identity against golden output fixtures in
#     choice_model/tests/fixtures/ (verified against the D66/a6a3986 reference). Set GATES_MODE=live to compare live
#     against the in-tree reference snapshot in choice_model/tests/reference/a6a3986/R instead.
#   - test_params verifies parameter/shim invariants against the in-tree snapshot in choice_model/tests/reference/aa74f84/R.
#   - D72 (2026-12-06): the default preset is d72. ident_new and projid keep checking the frozen s14 preset against the D66
#     fixtures / a6a3986 reference; ident_d72 and projid_d72 check the d72 default against its own baseline fixtures in
#     choice_model/tests/fixtures/defaults_d72.rds and choice_model/tests/fixtures/d72/ (written at D72; no reference code).
#   - D74 (2026-12-07): GATE_SCOPE=current skips the frozen-preset identity steps (ident_legacy, ident_new, projid) for
#     routine changes. Default GATE_SCOPE=full runs everything; use it before a release or re-baseline.
# Add a new test file to the list below when you add one.
# =============================================================================
set -u
[ -f choice_model/R/00_params.R ] || { echo "run from the repository root"; exit 2; }
ROOT=$(pwd); SCR=${1:-/tmp/hisim_gates}; L=$SCR/gate_logs
MODE=${GATES_MODE:-fixture}
SCOPE=${GATE_SCOPE:-full}
case "$SCOPE" in full|current) ;; *) echo "GATE_SCOPE must be full or current"; exit 2;; esac
echo "gate scope: $SCOPE"
mkdir -p "$L"; rm -f "$L"/*.log; : > "$L/timing.txt"; : > "$L/rc.txt"
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
REF0="$ROOT/choice_model/tests/reference/aa74f84/R"
REF1="$ROOT/choice_model/tests/reference/a6a3986/R"
FX="$ROOT/choice_model/tests/fixtures"
step() { n=$1; shift; s=$(date +%s); echo "[$(date +%H:%M:%S)] START $n"; "$@" > "$L/$n.log" 2>&1; rc=$?; echo "$n $rc" >> "$L/rc.txt"; e=$(( $(date +%s)-s )); printf "[%s] END   %-24s exit %d  %dm%02ds\n" "$(date +%H:%M:%S)" "$n" $rc $((e/60)) $((e%60)) | tee -a "$L/timing.txt"; tail -n 1 "$L/$n.log" | cut -c1-150; }
if [ "$SCOPE" = "current" ]; then
  :
elif [ "$MODE" = "live" ]; then
  step ident_legacy Rscript choice_model/tests/check_defaults_identity.R "$REF1" legacy
  step ident_new Rscript choice_model/tests/check_defaults_identity.R "$REF1" new
else
  step ident_legacy Rscript choice_model/tests/check_defaults_identity.R --fixture="$FX/defaults_legacy.rds" legacy
  step ident_new Rscript choice_model/tests/check_defaults_identity.R --fixture="$FX/defaults_new.rds" new
fi
step ident_d72 Rscript choice_model/tests/check_defaults_identity.R --fixture="$FX/defaults_d72.rds" d72
step test_params Rscript choice_model/tests/test_params.R "$REF0"
for t in test_esi_contrib test_esi_passthrough test_p4_preset test_fam_cell_pool test_oep_trim_realloc test_tau_norm test_mbi_member test_offer_mix test_offer_two_way test_displaced_income test_ecd_shifter test_p5_nondep test_p5_nondep_scenario test_p5_age_coverage test_scenario_state test_switches test_p5_kids test_p5_medikids test_p5_mbk test_p5_mbk_b test_p5_fmap100 test_medicare_buyin test_hom_key test_homogeneity test_pl119_71301 test_grid_schedules test_path_ledger test_public_option_choice test_po_report; do
  [ -f "choice_model/tests/$t.R" ] && step $t Rscript choice_model/tests/$t.R
done
if [ "$SCOPE" = "current" ]; then
  :
elif [ "$MODE" = "live" ]; then
  step projid Rscript choice_model/tests/check_projection_identity.R "$REF1" 2027,2028 --references="$ROOT/references" --keep="$SCR/projid"
else
  step projid Rscript choice_model/tests/check_projection_identity.R 2027,2028 --fixtures="$FX" --references="$ROOT/references" --keep="$SCR/projid"
fi
step projid_d72 Rscript choice_model/tests/check_projection_identity.R 2027,2028 --preset=d72 --fixtures="$FX/d72" --references="$ROOT/references" --keep="$SCR/projid_d72"
echo "--- summary: any nonzero exit below is a failed gate ---"; cat "$L/rc.txt"
for g in ident_legacy ident_new ident_d72 projid projid_d72; do [ -f "$L/$g.log" ] && grep -h "IDENTICAL\|DIFFERENT" "$L/$g.log"; done | sort | uniq -c
echo ALLDONE | tee -a "$L/timing.txt"
