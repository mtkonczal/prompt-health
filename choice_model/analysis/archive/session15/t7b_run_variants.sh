#!/bin/bash
# t7b part 3: two physically motivated variants at spend_scale 1 (AV_ref set by interpolating s15_t7b_r0_variants.csv to R0 1.035).
cd /Users/mtkonczal/Documents/command_line_AI_projects/cracking_HISIM2
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 HISIM_GENEROSITY=1 HISIM_SPEND_SCALE=1 HISIM_GEN_EPS=0.2
R=choice_model/analysis/t7b_decomp.R; L=choice_model/output
date > $L/s15_t7b_var_time.txt
HISIM_GEN_AVREF=0.875 HISIM_T7B_MASK=csrrel Rscript $R 1.05e-3 0.024 varA_csrrel_e02_av875 > $L/s15_t7b_varA.log 2>&1; date >> $L/s15_t7b_var_time.txt
HISIM_GEN_AVREF=0.915 HISIM_T7B_MASK=csr1 Rscript $R 1.05e-3 0.024 varB_csr1_e02_av915 > $L/s15_t7b_varB.log 2>&1; date >> $L/s15_t7b_var_time.txt
echo DONE >> $L/s15_t7b_var_time.txt
