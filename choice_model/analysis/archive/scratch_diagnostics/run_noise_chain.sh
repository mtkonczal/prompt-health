#!/bin/bash
# D37b noise benchmark: full tagged chain. Usage: run_noise_chain.sh SEED   (builds SEEDp and SEEDh tags s<last3>p / s<last3>h)
cd /Users/mtkonczal/Documents/command_line_AI_projects/cracking_HISIM2
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 HISIM_DUAL_SEED=$1
short=s${1: -3}
for mode in person hiu; do
  tagc=${short}${mode:0:1}
  export HISIM_BASE_TAG=$tagc HISIM_DUAL_DRAW=$mode
  for s in run_base_file run_reweight run_marketplace_adjust run_wealth_impute; do
    Rscript base_file/$s.R > scratch/noise_${tagc}_$s.log 2>&1 || { echo "FAIL $tagc $s" >> scratch/noise_chain_done; exit 1; }
  done
  echo "ok $tagc" >> scratch/noise_chain_done
done
