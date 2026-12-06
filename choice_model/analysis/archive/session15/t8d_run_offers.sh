#!/bin/bash
# t8d: kappa fits and validate.R in both offer modes at the consistent-CSR variant (theta 0.030, beta 1.05e-3).
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 HISIM_GENEROSITY=1 HISIM_GEN_FORM=csr HISIM_SPEND_SCALE=1
export HISIM_FIT_BETA=1.05e-3 HISIM_FIT_THETA=0.030 HISIM_PROGRESS_TAG=_s15_t8d_off
O=choice_model/output; T=$O/s15_t8d_off_time.txt
date > $T
Rscript choice_model/analysis/fit_offers.R fit -3.5 > $O/s15_t8d_fit_perm.log 2>&1; date >> $T
Rscript choice_model/analysis/fit_offers.R fit -2.1 > $O/s15_t8d_fit_temp.log 2>&1; date >> $T
kp=$(grep -o "fit: kappa [0-9.e+-]*" $O/s15_t8d_fit_perm.log | tail -1 | awk '{print $3}')
kt=$(grep -o "fit: kappa [0-9.e+-]*" $O/s15_t8d_fit_temp.log | tail -1 | awk '{print $3}')
echo "kappa perm $kp temp $kt" >> $T
HISIM_OFFERS=1 HISIM_OFFER_KAPPA=$kp Rscript choice_model/validation/validate.R 1.05e-3 0.030 1 > $O/s15_t8d_validate_perm.log 2>&1; date >> $T
HISIM_OFFERS=temp HISIM_OFFER_KAPPA=$kt Rscript choice_model/validation/validate.R 1.05e-3 0.030 1 > $O/s15_t8d_validate_temp.log 2>&1; date >> $T
echo ALLDONE >> $T
