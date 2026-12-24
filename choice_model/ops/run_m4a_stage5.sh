#!/bin/bash
# Medicare for America stage 5: main cases, then each sensitivity in its own process, one at a time (a case peaks near 9 GB). Skips a sensitivity already saved since the engine last changed.
# Usage, from the repo root: bash choice_model/ops/run_m4a_stage5.sh [sens]     "sens" skips the main cases
set -e
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 R_MAX_VSIZE=10Gb
[ "$1" = "sens" ] || Rscript choice_model/breadth/12_m4a_stage5.R
for k in 1 2 3 4 5 6 7; do
  o=choice_model/output/m4a_stage5_sens_$k.csv
  if [ "$o" -nt choice_model/R/32_m4a.R ]; then echo "have $k"; else M4A_SENS=$k Rscript choice_model/breadth/12_m4a_stage5.R; fi
done
Rscript choice_model/breadth/12_m4a_stage5_table.R
Rscript choice_model/breadth/13_m4a_stage6.R
