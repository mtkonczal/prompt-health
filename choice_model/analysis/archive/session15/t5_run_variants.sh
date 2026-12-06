#!/bin/bash
# Session 15 t5: baseline-only aligned projection variants, one R process at a time.
cd "$(dirname "$0")/../.." || exit 1
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
run() { tag=$1; shift; echo "$(date +%T) start $tag" >> choice_model/output/s15_t5_variants.progress
  env "$@" Rscript choice_model/run_projection.R aligned 2026:2036 baseline s15_t5_$tag > choice_model/output/logs/s15_t5_$tag.log 2>&1
  echo "$(date +%T) end $tag rc=$?" >> choice_model/output/s15_t5_variants.progress; }
run ref HISIM_X=0
run mcdonly HISIM_PROJ_ALIGN=MCD
run mktonly HISIM_PROJ_ALIGN=MKT
run share011 HISIM_ESI_SHARE_G=0.011
run emp HISIM_EMP_REWEIGHT=1
run share005 HISIM_ESI_SHARE_G=0.005
run share013 HISIM_ESI_SHARE_G=0.013
run emp_share011 HISIM_EMP_REWEIGHT=1 HISIM_ESI_SHARE_G=0.011
run allalign HISIM_PROJ_ALIGN=MCD,MKT,ESI,OFF
echo "$(date +%T) ALL DONE" >> choice_model/output/s15_t5_variants.progress
