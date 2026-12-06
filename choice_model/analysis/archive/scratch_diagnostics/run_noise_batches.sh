#!/bin/bash
cd /Users/mtkonczal/Documents/command_line_AI_projects/cracking_HISIM2
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
rm -f scratch/noise_batches_done
for t in s507p s507h s508p s508h s509p s509h; do
  HISIM_NOISE_TAG=$t Rscript choice_model/analysis/p5_medikids_noise_batch.R > scratch/noise_batch_$t.log 2>&1 || { echo "FAIL $t" >> scratch/noise_batches_done; exit 1; }
  echo "ok $t" >> scratch/noise_batches_done
done
echo ALLDONE >> scratch/noise_batches_done
