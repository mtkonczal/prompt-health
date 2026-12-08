#!/usr/bin/env bash
# CBO 61734 path, premium-level arms (addendum 2026-12-08, reported only). One R process at a time.
set -euo pipefail
cd "$(dirname "$0")/../.."
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
for s in 0.95 0.89; do
  tag="v61734_d72_s$(echo $s | tr -d .)"
  sp=$(python3 -c "print(repr($s/1.1253))")
  Rscript choice_model/run_projection.R aligned 2026:2035 baseline,perm_offers "$tag" --preset=d72 --set="prem_scale=$s,spend_scale=$sp"
  Rscript choice_model/analysis/vintage61734_path_score.R "$tag"
done
echo ALLDONE
