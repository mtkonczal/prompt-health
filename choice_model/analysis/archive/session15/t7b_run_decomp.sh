#!/bin/bash
# t7b: four decomposition configurations, one R process at a time.
cd /Users/mtkonczal/Documents/command_line_AI_projects/cracking_HISIM2
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
R=choice_model/analysis/t7b_decomp.R; L=choice_model/output
date > $L/s15_t7b_runs_time.txt
Rscript $R 1.05e-3 0.030 def > $L/s15_t7b_def.log 2>&1; date >> $L/s15_t7b_runs_time.txt
export HISIM_GENEROSITY=1 HISIM_GEN_EPS=0.3 HISIM_GEN_AVREF=0.90 HISIM_SPEND_SCALE=1
HISIM_T7B_MASK=none Rscript $R 1.05e-3 0.024 v2_none > $L/s15_t7b_v2_none.log 2>&1; date >> $L/s15_t7b_runs_time.txt
HISIM_T7B_MASK=csr1 Rscript $R 1.05e-3 0.024 v2_csr1 > $L/s15_t7b_v2_csr1.log 2>&1; date >> $L/s15_t7b_runs_time.txt
HISIM_T7B_MASK=all1 Rscript $R 1.05e-3 0.024 v2_all1 > $L/s15_t7b_v2_all1.log 2>&1; date >> $L/s15_t7b_runs_time.txt
echo DONE >> $L/s15_t7b_runs_time.txt
