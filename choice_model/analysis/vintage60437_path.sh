#!/usr/bin/env bash
# CBO 60437 vintage test, 2026-34 path (PROMPT v0.1.10). Pre-registered:
# docs/research/preregistrations/vintage60437_addendum_2026-12-08_path.md (commit before running, D28).
# Four sequential runs (one R process at a time): P1 central (A1 parameters, prem 0.89), P2/P3 knob band (0.85, 0.92),
# P4 sensitivity (d72 parameters at the same inputs). Then the scoring script.
set -euo pipefail
cd "$(dirname "$0")/../.."
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
A1="beta=0.00133604423139269,un_debt_theta=0.041715479435322,offer_kappa=0.000229943013599743"
VIN="--sched=cbo2024 --vintage=b241204f --hgrowth=growth_b2025_pct --align=MKT --align_source=60039"
AFF="affordability_pct=8.69835555555556"
run() {  # tag, prem_scale, parameter set
  local tag=$1 s=$2 par=$3
  local sp; sp=$(python3 -c "print(repr($s/1.1253))")
  Rscript choice_model/run_projection.R aligned 2026:2034 baseline,perm_offers "$tag" --preset=d72 \
    --set="${par:+$par,}prem_scale=$s,spend_scale=$sp,$AFF" $VIN
}
run v60437_P1_s089 0.89 "$A1"
run v60437_P2_s085 0.85 "$A1"
run v60437_P3_s092 0.92 "$A1"
run v60437_P4_d72  0.89 ""
Rscript choice_model/analysis/vintage60437_path_score.R
echo ALLDONE
