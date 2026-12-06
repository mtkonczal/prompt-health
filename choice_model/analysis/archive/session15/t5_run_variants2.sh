#!/bin/bash
# Session 15 t5: rerun of the employment variants after restricting the reweighting to ages 16-64.
cd "$(dirname "$0")/../.." || exit 1
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
run() { tag=$1; shift; echo "$(date +%T) start $tag" >> choice_model/output/s15_t5_variants2.progress
  env "$@" Rscript choice_model/run_projection.R aligned 2026:2036 baseline s15_t5_$tag > choice_model/output/logs/s15_t5_$tag.log 2>&1
  echo "$(date +%T) end $tag rc=$?" >> choice_model/output/s15_t5_variants2.progress; }
mkdir -p choice_model/output/s15_t5_emp_v1_65plus
mv choice_model/output/projection_aligned_s15_t5_emp.* choice_model/output/projection_aligned_s15_t5_emp_share011.* choice_model/output/s15_t5_emp_v1_65plus/
run emp HISIM_EMP_REWEIGHT=1
run emp_share011 HISIM_EMP_REWEIGHT=1 HISIM_ESI_SHARE_G=0.011
echo "$(date +%T) ALL DONE" >> choice_model/output/s15_t5_variants2.progress
