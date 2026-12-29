#!/bin/bash
# Medicare for America stage 5: main cases, then each sensitivity in its own process, one at a time (a case peaks near 9 GB). Skips a sensitivity saved since the engine, the settings and the stage 5 script last changed.
# Usage, from the repo root: bash choice_model/ops/run_m4a_stage5.sh [sens]     "sens" skips the main cases
set -e
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 R_MAX_VSIZE=10Gb
[ "$1" = "sens" ] || Rscript choice_model/policies/m4a_stage5.R
for k in 1 2 3 4 5 6 7; do
  o=choice_model/output/m4a_stage5_sens_$k.csv
  if [ -f "$o" ] && [ -z "$(find choice_model/R choice_model/settings.R choice_model/policies/m4a_stage5.R -newer "$o" -type f)" ]; then echo "have $k"; else M4A_SENS=$k Rscript choice_model/policies/m4a_stage5.R; fi
done
Rscript choice_model/policies/m4a_stage5_table.R
Rscript choice_model/policies/m4a_stage6.R
