#!/usr/bin/env bash
# Registered public option score runs (docs/research/decisions/public_option_score_decisions.md). One R process at a time, thread-pinned.
# Usage: bash choice_model/ops/run_po_score.sh [window|sens|all]   (default all). A run with a .done marker is skipped; delete the marker to rerun it.
# The projection writes its CSV year by year, so a stopped run leaves a partial CSV: only the .done marker (written on rc 0) counts as finished.
# Raw outputs: choice_model/output/projection_aligned_<tag>.csv (+ .progress, .log); none is committed. Tables: choice_model/analysis/po_score_tables.R.
# H1 and H2 also pass --decomp=2028 (reporting rows only: the PTC decomposition of the no-offer arms in 2028).
set -u
cd "$(dirname "$0")/../.."
export OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
SCEN=baseline,perm_hh,perm_offers,po,po_enh,po_offers,po_enh_offers
run() {  # tag years extra-args po-args
  local tag=$1 yrs=$2 extra=$3 poa=$4 f=choice_model/output/projection_aligned_$1.done
  if [ -f "$f" ]; then echo "skip $tag (done)"; return; fi
  rm -f "choice_model/output/projection_aligned_$tag.csv" "choice_model/output/projection_aligned_$tag.progress"   # the projection appends: clear a stopped run's partial output
  echo "$(date '+%F %T') start $tag"
  # shellcheck disable=SC2086
  Rscript choice_model/run_projection.R aligned "$yrs" $SCEN "$tag" --preset=d72 --ledger $extra --po="$poa" > "choice_model/output/projection_aligned_$tag.log" 2>&1
  local rc=$?
  [ "$rc" -eq 0 ] && touch "$f"
  echo "$(date '+%F %T') end $tag rc=$rc"
}
W="2026:2035"; ST="--po_start=2028"; H1="statute=current_law,lambda=0.25,rho=0.25,wedge=0"
if [ "${1:-all}" != "sens" ]; then
  run po_H1 $W "$ST --decomp=2028" "statute=current_law,lambda=0.25,rho=0.25,wedge=0"
  run po_H2 $W "$ST --decomp=2028" "statute=current_law,lambda=0.5,rho=0.25,wedge=0"
  run po_H3 $W "$ST" "statute=po_benchmark,lambda=0.25,rho=0.25,wedge=0"
  run po_H4 $W "$ST" "statute=po_benchmark,lambda=0.5,rho=0.25,wedge=0"
  run po_H5 $W "$ST" "statute=po_benchmark,lambda=0.25,rho=0.25,wedge=0.05"
  run po_H6 $W "$ST" "statute=po_benchmark,lambda=0.5,rho=0.25,wedge=0.05"
  run po_R0 $W "$ST" "statute=current_law,lambda=0.25,rho=0,wedge=0"
  run po_R5 $W "$ST" "statute=current_law,lambda=0.25,rho=0.5,wedge=0"
fi
if [ "${1:-all}" != "window" ]; then
  B="statute=current_law,rho=0.25,wedge=0"
  run po_S_lambda01 2030 "$ST" "$B,lambda=0.1"
  run po_S_dm600 2030 "$ST" "$B,lambda=0.25,delta=-600"
  run po_S_dp300 2030 "$ST" "$B,lambda=0.25,delta=300"
  run po_S_rates100 2030 "$ST" "$B,lambda=0.25,rates=rates_100_100"
  run po_S_bl13 2030 "$ST" "$B,lambda=0.25,blended_private=1.3"
  run po_S_bl17 2030 "$ST" "$B,lambda=0.25,blended_private=1.7"
  run po_S_util100 2030 "$ST" "$B,lambda=0.25,util=1"
  run po_S_util110 2030 "$ST" "$B,lambda=0.25,util=1.1"
  run po_S_lpo05 2030 "$ST" "$B,lambda=0.25,l_po=0.05"
  run po_S_lpo12 2030 "$ST" "$B,lambda=0.25,l_po=0.12"
  run po_S_exit 2030 "$ST" "$B,lambda=0.25,exit_bound=TRUE"
  run po_S_nogrowth 2030 "--po_start=2030" "$B,lambda=0.25"   # years_since held at 0: the plan starts in 2030, so the rate-growth path is off
fi
echo "$(date '+%F %T') all done"
