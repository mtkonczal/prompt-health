#!/bin/bash
# D37b: reweight -> marketplace -> wealth for a tagged build. Usage: run_chain.sh TAG DUAL_DRAW
cd /Users/mtkonczal/Documents/command_line_AI_projects/cracking_HISIM2
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 HISIM_BASE_TAG=$1 HISIM_DUAL_DRAW=$2
for s in run_reweight run_marketplace_adjust run_wealth_impute; do
  /usr/bin/time -p Rscript base_file/$s.R > scratch/chain_$1_$s.log 2>&1 || { echo "FAIL $s" >> scratch/chain_done; exit 1; }
done
echo "ok $1" >> scratch/chain_done
