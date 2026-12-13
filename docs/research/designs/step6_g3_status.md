# Step 6 G3 (Medicare buy-in port): status, December 12, 2026

Nothing is committed. Nothing is half-edited.

## Changed files (uncommitted)

- `choice_model/R/26_medicare_buyin.R`: port to the 2021 log utility; employer offers; the `merged_65p` pool; `mbi_av_5564()`.
- `choice_model/R/00_params.R`: the `merged_65p` refusal now applies only when `mbi_cost_65p` is NA.
- `choice_model/tests/test_params.R`: the expectation for that refusal.
- `choice_model/tests/test_mbi_v02.R`: new test.
- `choice_model/ops/run_gates.sh`: one line added after the test loop.
- `docs/research/preregistrations/medicare_buyin_v02_score_decisions.md`: the Dec 12 addendum.

## Review fixes, all done

1. **Addendum.** It now discloses the exploratory pass and adds a freeze rule. It records the comparator design, computed by `mbi_av_5564()` on L:
   - `ffs_bare` 0.786, `ffs_medigap` 0.870, `ma_integrated` 0.808.
   - The chosen design is `ma_integrated`.
2. **ESI ledger.** With offers on, the ESI line and the net federal lines are NA, with the note "offer/voluntary split not built".
3. **Bisection CV solver.** It stops if any row is still open after 200 iterations. The test now includes a hand-checked family with the composite (HIU 18, 7 composite columns):
   - The written-out log-sum matches the module's to within 4.5e-13.
   - The CV is $7,419.33 from the solver and $7,419.33 from `uniroot` on the hand-written log-sum.

## Second review, should-fixes (done, uncommitted)

1. **Addendum freeze rule** reworded: the addendum was written after the exploratory run; nothing in it responds to that run, and nothing changes after its commit. It also discloses that the comparator AVs were computed after that run, although the rule required them first.
2. **Two open owner items** recorded in the addendum: (a) `mbi_ma_pay_ratio` does not exist; `mbi_ma_util` scales spending and so moves OOP and AV; (b) the AV divides Medicare-priced OOP by commercial-priced spending. No buy-in score runs until both are ruled.
3. **`test_mbi_v02.R`:** section 4b hand-checks, from the raw CSVs, one single's and one family's (column UN) Medicare OOP and net premium, and `oop_medicare()` under `ffs_bare` and `ma_integrated` (`mbi_ma_util` 1.0 and 1.1). Section 5 hand-checks the buy-in-only branch of the family CV solver. The ledger reference is now buy-in off at the base offer state `dv0` (as `mbi_reference()`), not at the scenario drops.

Test after these fixes: `test_mbi_v02` ALL PASS (33 checks, 168 s), log `/private/tmp/claude-501/s/474342502124/scratchpad/g3fix_test.log`. The other three tests below were not rerun (no model file changed).

## Final test run (before the second review)

All four tests passed. Logs are in `choice_model/output/step6_g3/`, which is gitignored.

| Test | Result | Log |
|---|---|---|
| `test_params` | passed | `r_test_params.log` |
| `test_mbi_v02` | ALL PASS, 317 s | `r_test_mbi_v02.log` |
| `test_mbi_member` | ALL PASS | `r_test_mbi_member.log` |
| `check_v02_fixture` | IDENTICAL | `r_check_v02_fixture.log` |

The same folder also holds:
- the earlier logs `t1.log`, `t2.log`, `check_v02_fixture.log`, `test_mbi_member.log` and `test_medicare_buyin.log`;
- the scripts `av.R` (design AVs) and `dbg1.R` (debug).

## Exploratory pass, disclosed in the addendum

- Run: about 15:43 ET on HEAD `a17da0b` plus the uncommitted G3 changes.
- Settings: design `ffs_medigap`, pool `standalone_55_64` at a fixed premium of $13,189, ages 55 and over, `mbi_lambda` 0.1 in choice-index units.
- It was one evaluation plus one offer pass, not the registered two-pass solve.
- Take-up: 2.55M. Offers lost: 0.81M.

## Open issues

- **Offer/voluntary ESI split not built.** With offers on, the ESI line and the net federal lines are NA.
- **`merged_65p` treats the 65+ pool as infinitely large.** The 65+ count is not a parameter, so the enrollees' own cost does not move the premium.
- **No full two-pass `mbi_solve()` with offers has been run.**
