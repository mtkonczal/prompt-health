#!/bin/bash
# ARCHIVED 2026-11-28 (NewPath Phase 1, task 3). Do not run or source. This file belongs to the session 15d "config A" machinery (t9_prelude.R masked base::readRDS() and base::source() in the global environment to scale pe_slcsp_tu and to override beta, theta and kappa). That pattern is retired: no production or analysis script may mask readRDS() or source().
# Replacement, explicit and with no masking: cm_params(prem_scale = 0.89, spend_scale = 0.7909, fam_segment = TRUE, un_debt_theta = 0.0528, beta = 1.085e-3, offer_kappa = 2.304e-4, offer_kappa_temp = 5.173e-5) (config A as recorded in PROGRESS_PLAN.md D29; verify the numbers there before use). prem_scale is applied in person_benchmark() (choice_model/R/03_singles_data.R), the same device the prelude used. choice_model/run_projection.R accepts the same overrides as --set=name=value,... . Config A is a sensitivity-bracket endpoint, not a default (NewPath section 0).
# t9 config A environment: source this (. t9_cfgA.sh [scale]) before running t9_* wrappers.
# Premium scale S (default 0.89); spend_scale = (1/1.1253) * S so the premium-level change alone does not move the loss ratio.
S=${1:-0.89}
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1
export HISIM_PREM_SCALE=$S
export HISIM_SPEND_SCALE=$(awk -v s=$S 'BEGIN{printf "%.6f", s/1.1253}')
export HISIM_FAM_SEGMENT=1
