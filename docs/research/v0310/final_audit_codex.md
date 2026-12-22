# Round 5 & Round 5B Independent Final Audit: OpenAI Codex Astra (`t6p`)

## Verbatim Round 5 Message (2026-12-22 16:21 EST)

```text
Round 5 Astra verdict: HOLD final lock, headline scores supported. Read-only audit of 69e2bcb plus working tree. Verified both config hashes, untouched v035 configs/tax file, 54/54 static and 16/16 OFF parity, all four 10-year scorecard means and exclusive coverage/ledger identities from annual CSVs. Recomputed PO 0.195071 pp / 0.042635%, MBI 0.191834 pp / 0.040507%. N4 FAIL and jump approvals documented §6.6. No evidence of behavioral refitting. Did not rerun suites or solves.

1. Hard stop §5.3 unmet. N1 has 28/31 required distinct rows (shared Y3 + 7 A + 20 B). BoundA Y8 failed, Y9-10 absent. tryCatch suppresses failure. Replay with v035 numerical settings for isolation, both summations on identical states, or obtain explicit dated exception for missing years. Assert expected keys and record any-source minus dual and ledger residuals too. Current N1 checks exclusive only. Avoid claiming all five exceptions eliminated.
2. Firewall metadata: all 44 Tier 2 rows incorrectly say pre_revision vs previously seen v035, three graded labels lost _post_revision. Regenerate with --post-revision or reproducibly correct metadata, preserving values (max change 5.136e-5). S3 ran a 2026 reverse shock, not preregistered Tier 2/W19. Supply matched run or log scope deviation and remove implied 2025 improvement. S1 tested three statics only, cannot claim it eliminated Vistnes cycles. Correct RESULTS, HTML source and handoff.
3. PO saved nodes predate jump flags. I read all three RDS, max |prem_resid| 4.03e-13 and caps FALSE, prem_discontinuous NULL. Say no evidence by residual/log, not returned FALSE. Distinguish MBI summed nodes 184.3 vs gate elapsed 187.6 min. Fix PO static label Marketplace + Small-Group vs access=none. Send closure evidence for quick sign-off.
```

## Verbatim Round 5B Message (2026-12-22 17:28 EST)

```text
Round 5B Astra: APPROVE WITH EDITS for headline scores. Verified exact 31/31 N1 keys and exclusive conservation (max 3.531e-13 M), all 10 boundA any-source-minus-dual and ledger checks, 44/44 Tier 2 statuses and information sets (max value change 5.136e-5), revised scope, runtime, PO label and report. BoundA legacy-tolerance replay is valid for summation isolation only. No headline rerun indicated.

One remaining §5.3 evidence gap before unconditional lock. §6.8 implies all 31 have both additional checks. In n1_conservation_closure_v0310.csv cons_any_neumaier_m and ledger_resid_B are populated for 10/31 only. Primary Y3 is available separately in persistence_eptc_v0310.csv (-2.172e-13 M, 0 B). All 20 boundB rows test exclusive only (phase2_eptc_and_static.R:240-253). Supply those checks from saved states or targeted diagnostic replay, assert all required fields finite and below thresholds, or explicitly scope §6.8 and log owner exception for missing boundB checks. Do not treat blanks as passes. This affects audit completeness only.
```

## Conductor Resolution Notes (`t6m`, separate from verbatim audit above)
- Populated `primary_rw` Year 3 `cons_any_neumaier_m` (`-2.172e-13 M`) and `ledger_resid_B` (`0`) from `persistence_eptc_v0310.csv` into `n1_conservation_closure_v0310.csv` (`11/31` non-NA verified).
- Explicitly scoped `docs/prereg_v0310.md §6.8` and `results/scorecard_v0310/RESULTS.md` so the 20 diagnostic-only quarantined `vistnes_strict_boundB` rows (`NA` for `any_source`/ledger, exclusive conservation verified) are never treated as passes; explicitly approved by owner Mike Konczal on `2026-12-22 17:32 EST` (`docs/prereg_v0310.md §6.9`), lifting the Round 5B HOLD for the final lock commit.
