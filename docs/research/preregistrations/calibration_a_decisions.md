# Calibration A (D85): decisions

Registered December 12, 2026, before any A run. Roadmap Step 4. Reviewed by an Opus critical reviewer; its fixes are adopted.

**Base.** L as locked under D89: `choice_model/config/v02_literature.R`, SHA-256 `88c95418fc8a4ec4e2fa5999baaa5ccd718b096d35a2c4ab70893e6491c87935`, on the D87 code. A runs on a commit where the Step 3 L fixture (`choice_model/tests/check_v02_fixture.R`) passes; the script checks this. L's config is never edited.

**One parameter.** A sets the shared 2021 β (`beta_single_2021 = beta_family_2021`) so that Backcast 1's individual-market change equals −18.0%. Everything else is held at L: both θ fields (0.025), `mu`, `mu_family`, the four offer slopes, the D87 flags, all inputs. Baseline shifters are recalibrated at each β, as in every graded run.

**Target.** Backcast 1 exactly as graded ([Tier 2 decisions](tier2_backcasts_decisions.md), Addendum 1): 2025 base, enhanced credits to the 2026 statutory schedule, premiums re-solved, `individual_market` (MKT + OFF), percent change. Reference −18.0%, as D85 states. KFF's headline is −18%; its levels (25.2M to 20.5M) give −18.65%, and their rounding allows about −18.3% to −19.0%. D85's literal −18.0 stands; the gap is recorded here and in the results memo. Under D85 this becomes fitting evidence for A only.

**Script.** `choice_model/validation_v2/14_calibration_a.R`. Each evaluation runs the graded code unchanged as a subprocess: `02_backcast_real_world.R OUT --beta VALUE --backcast1-only`, where `--beta` overrides only the two β fields and `--backcast1-only` stops after Backcast 1 is written. The script requires a clean tree for the model code, the Tier 1 harness, both scripts, L's config and this preregistration. Grid points may run two at a time (`--jobs=2`), under the owner's December 12 exception allowing two R processes; nothing else in R runs alongside, and the results do not depend on the order.

**Reproduction check.** At L's β (58.0942365471909) the individual-market change must equal the D89 new-L value (`results/validation_v2/d89_refit/d89_backcast_1_three_columns.csv`, −26.46%) within 10⁻⁸ before anything else counts.

**Search.**
1. Evaluate f(β) = change + 18.0 on the grid β ∈ {5, 10, 20, 30, 40, 50} plus L's β.
2. If no adjacent grid interval brackets zero (a sign change or a zero), add β = 2.5 and 1. If no interval in [1, L's β] brackets zero, stop.
3. If several intervals bracket zero, choose the one with the highest upper end (nearest L's β) and report the others.
4. Every evaluation uses β rounded to 15 significant digits, the precision the config stores. Within the chosen interval, solve by `uniroot` (β tolerance 0.001). Select the evaluated β inside that interval with the smallest |f|. Accept if |f| ≤ 0.1 pp there.
5. A failed evaluation at any point stops the search.

**Lock.** Write `choice_model/config/v02_anchored_2026.R` (L's file with only the two β literals replaced) and its `.sha256`. Commit both before any policy score.

**Report next to L** (band status shown, not a grade): Tier 1 moments with the D82a bands at L's offer slopes (A is expected to sit outside the CommCare band); Backcast 1 by FPL band, metal and platform, and Backcast 2, from `02_backcast_real_world.R --beta`. A's Backcast 1 is a fit, not a test.

**Freeze A's 2027 forecasts.** Order: commit A's config and hash with a dated addendum here naming A's SHA-256; run `predict_2027.R --calibration=A results/validation_v2/prospective_2027_forecasts_A.csv` (its firewall covers A's config, hash, this preregistration and the D81 files); commit the forecast file. All of this precedes the first D81 source publication (CMS early-2027 effectuated enrollment). No 2027 enrollment data, including PY2027 open-enrollment snapshots, were consulted for A. Those forecasts and ARPA (once a pre-ARPA vintage exists) are A's only graded tests. L's graded 2027 forecasts remain old L's frozen file; new L's 2027 numbers are reported beside them, ungraded (D89).

**Stop rule.** Stop and go to the owner if the reproduction check fails, no interval in [1, L's β] brackets the target, an evaluation fails, or the rounded root misses |f| ≤ 0.1 pp.

## Addendum 1 (December 12, 2026): A's lock

The search ran from `352a918` as registered: 11 evaluations; reproduction at L's β matched D89 (−26.4605%); chosen bracket [20, 30]; selected β = 25.0107547397275, Backcast 1 individual market −18.00002% (|f| = 0.00002 pp). `choice_model/config/v02_anchored_2026.R` differs from L's config only in the two β literals. SHA-256 `33be5f26b6d0c9e5a3c0b198bbcb55748a909c9a1ff6df4cbdd40b3cc2c34235`. `predict_2027.R --calibration=A` must see this hash. Trace and Tier 1 report: `results/validation_v2/calibration_a/`.
