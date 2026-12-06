# NewPath Phase 3, task 1: the `pub`-child fix (DESIGN ONLY, no model code, nothing run)

Branch `p4-diag-fix` (from main 6068853). Written 2026-11-28 after reading `session15b_t7c_report.md`, `R/07` (data), `R/08` (cover codes,
availability, type counts, alpha), `R/09` (calibration), `R/10` (claims), `p2_consensus_2026-11-28.md` and `p2_design.md` (branch
`p2-scenario`, read only). Line numbers are for main 6068853. All effect sizes below are arithmetic on the t7c decomposition and are
**conjecture, not results**; nothing was run. Items that change empirical meaning are marked **[EM]**.

## 1. The current mapping and the coupling

`mem$pub` (07:34) is the model's Medicaid/CHIP eligibility flag (PolicyEngine rules OR reported). Cover codes come from
`fm_member_cover()` (08:45-60), type labels from `fm_member_type()` (08:63-67):

| Alternative | pub member | non-pub member (lawful) |
|---|---|---|
| UN | U | U |
| PUB | **M** | U |
| EF1/EF2 | **F** (on the employer family plan, type ESI) | F |
| EPO1/2 | **M** | F |
| ECD1/2 | child: **D** (employer plan with Medicaid secondary, type ESI); adult pub: F | F |
| S*, SPO* | S taker; SPO: pub M | U (S*) |
| mB/mS/mG | **M** (type MCD) | F (type MKT) |
| oB/oS/oG | **M** | F |
| SMk | taker S; pub **M** | F |

Two facts follow.

1. On the employer side the model already has all three splits for a family with pub children: everyone on the plan (EF), adults on
   the plan and pub members on Medicaid (EPO), and children on both (ECD). On the marketplace side there is **one** variant:
   `on_plan = lawful & !pub` (07:44), so a pub member can never be on a marketplace plan and is always `M`. The same holds for
   SMk and for the outside-marketplace alternatives. There is no "whole family on the marketplace" alternative for an HIU with a pub child.
2. Medicaid take-up is therefore 100% for every pub member whenever the family picks any non-employer alternative that
   covers the adults, and the member's type moves from ESI (under EF) to MCD (under mB, SMk). The member's utility changes by
   `delta_MCD[cell] - delta_ESI[cell]` (09:7, shifter = sum over types N_t delta_t[cell]) plus the Medicaid cost-sharing term
   (2% of spending, `prm$mcd_oop_share`). Take-up is a property of the *flag*, not of the member's revealed behaviour.

**Why this forces the Medicaid jump when families leave ESI** (t7c section 2b(iii), established there): in the glitch test 100% of
the +0.47M Medicaid gain is pub-flagged members, ESI falls 0.46M among pub members and MCD rises 0.47M, all children (0-5: +0.15,
6-18: +0.32), 85% in 138-200% FPL. Medicaid/ESI-decline is 0.47/0.75 = 0.63 (cf2: 0.41/1.00) against CBO 0.1/0.6 = 0.17. The same
artifact is in the refreshed projections: the enhanced-credit Medicaid change is +0.50M (perm_offers, 2026) and the Phase 1
refresh report (flag 4) and the README flag it as the known pub-child artifact.

**Who the +0.47M is (t7c, the figure the options must be sized on):** by observed coverage of the pub member in the newly affected
HIUs: observed on Medicaid (0.82M of them) +0.25M; observed ESI (0.61M) +0.17M; observed uninsured (0.13M) +0.05M.
Caution: `obs_type` (07:105) gives priority to employer coverage, so the "observed ESI" group contains children who report **both**
ESI and Medicaid (the ECD cases); the share of duals in the 0.61M is not known from t7c and must be measured before any option
is sized (see section 6).

## 2. Three structural options

All three are behind one switch, default off, and leave the Session 14 path untouched when off (section 4).

### Option A (recommended first step): take-up on exit, one explicit parameter pi

Keep the alternatives. Replace the hard-coded `M` for pub members that were **not observed on Medicaid** with a member who takes
Medicaid with probability `pi` and is uninsured otherwise, under the alternatives that do not cover them
(mB/mS/mG, oB/oS/oG, SMk, PUB, SPO*, S*): a new cover code `Q`. Members observed on Medicaid (`cov_medicaid_adj == 1`, including
duals) stay `M` with probability one, EPO/SPO keep `M` by definition of the alternative (the family has chosen to put the child on
public coverage), EF and ECD are unchanged. `pi = 1` is the Session 14 model; `pi = 0` is the "revealed non-participant" limit.

| Element | Change |
|---|---|
| Data (07) | new member columns `pub_take = pub & cov_medicaid_adj == 1` and `pub_exit_w = ifelse(pub & !pub_take, pi, 1)`, built in `build_families()` from base-year observed data. In scenarios they are copied unchanged (they are observations, like `obs`). |
| Alternatives | none added |
| Availability (08:214) | unchanged: `PUB`, `EPO`, `ECD` still key on `n_pub`, `split_ok`, `has_pubkid` (eligibility flags, not take-up) |
| Cover codes (08:45) | `Q` for pub non-takers under non-employer alternatives, with member weight `pi` |
| Type counts (08:244) | `N_MCD += pi`, `W_MCD += pi * wgt`, `W_UN += (1 - pi) * wgt` for each `Q` member (counts become fractional) |
| Moments (08:72, claims 10:36) | out-of-pocket for a `Q` member `= pi * mcd_oop_share * S + (1 - pi) * uninsured_cost(S)` (an expected-cost mixture). Flag **[EM]**: this treats take-up as a deterministic fraction and understates the variance of a member's cost relative to a true two-state mixture; a variance-preserving version needs a pairwise (HIU-level) mixture and is not worth it for a bracket |
| Claims | none: neither M nor U members are on a plan |
| GNL alpha (08:262) | `PUB` nest share `+= pi * w`, `UN` share `+= (1 - pi) * w` for `Q` members; the base-year alpha is kept in scenarios (consensus decision 2) |
| Shifters (09:89-95) | unchanged formula; the MCD shifter enters with the fractional count `pi` |
| Calibration targets | the targets are member type counts under each HIU's observed alternative (09:90-93). If `fm_observed_alt()` is left on the Session 14 cover (so the observed alternative of every HIU is unchanged), the MCD targets fall by `(1 - pi) x` weight of pub non-takers whose observed alternative puts them on `M`; `delta_MCD` is recalibrated; ESI and MKT targets are unchanged. Sizing needs one printed diagnostic (section 6) |
| Joint-fit targets | the Session 14 fit (D19: beta, theta, kappa to CBO 60437 insured +3.4M, employer -3.5M, benchmark -7.6%) used the Session 14 mapping; at `pi < 1` the enhanced-credit Medicaid and insured responses move (conjecture: Medicaid change +0.50M falls by `(1 - pi) x` the non-taker part; insured falls by the same amount for children who become uninsured instead). At `pi < 1` as a default the joint fit must be redone under D28 (pre-registered, no tuning on held-out scores); as a sensitivity it is just reported |

Why this avoids the `fam_mcd_keep` failure: that switch (pruned, 22-30 min non-convergent runs in t8c) relabeled pub-ESI children
as Medicaid in the *targets*, producing cells with tiny or zero targets for a type that has no base-year support. Option A
relabels no target and creates no new type; `pi` is an externally set parameter and the identification problem is stated, not hidden.

Where `pi` comes from: not from memory. It must be set from a verified published take-up figure for Medicaid/CHIP-eligible children
who lose or do not have employer coverage (candidates: CMS/ASPE/MACPAC child take-up estimates; CBO 58313 itself gives only totals),
and reported as a bracket `pi in {1 (Session 14), 0.5, 0}` until sourced. This is an owner-level input.

### Option B: choice-driven alternatives (a real "whole family on the marketplace" alternative)

Add marketplace and SMk variants in which pub children are on the family plan at full price: `mB_K, mS_K, mG_K`, optionally `oX_K`,
`SMk*_K`. Cover code `F` for the pub child (type MKT), the child is not credit-eligible (a Medicaid-eligible person cannot receive the
credit, true by statute regardless of enrollment), so the premium rating includes the child (`rate_w`, `rate_on` must count the child
on the plan, 07:43-53) while `rate_elig` excludes the child (`ptc_elig_m` already needs `!pub`).

| Element | Change |
|---|---|
| Alternatives | up to 3 (marketplace) + 3 (outside) + 12 (SMk) new columns; `fm_alts`, every H x J object, `fm_tier`, claims keys and the moment keys grow |
| Availability | only where the HIU has a pub child and an on-plan adult (`has_pubkid & n_on > 0`) |
| Cover codes | new variant of the marketplace mapping with pub children `F` |
| Type counts | the child counts as MKT under the `_K` alternatives, MCD under the plain ones |
| Shifters | none new: existing `delta_MKT[cell]` applies to the child |
| Calibration targets | no new targets, but the observed-alternative matcher (09:28-40) now has more candidates and the base-year observed alternative of HIUs with a pub child may switch to `_K`; MKT targets and `delta_MKT` move slightly |
| Expected effect | small on the Medicaid gain (a conjecture): the child on Medicaid costs 2% of spending and no premium and carries `delta_MCD`, so the plain alternative stays preferred unless the family's cell has `delta_MKT > delta_MCD` or the premium is trivial. This option makes the structure complete but does not by itself remove the overshoot, which comes from the shifter asymmetry |
| Cost | the largest: +18 alternatives (about +70% columns) in every family evaluation, GNL alpha rows, claims, `eo_*` variants and `fm_availability`; moments and claims for the new keys (fast-path decomposition would extend); real memory and time, and every offer-module state multiplies it by four |

### Option C: member-level revealed take-up in the shifters (heterogeneity)

Give pub members a take-up type that is part of the calibrated shifter structure: split member type MCD into `MCD_obs` (observed on
Medicaid) and `MCD_x` (pub, not observed on Medicaid), each with its own `delta[cell]`.

| Element | Change |
|---|---|
| Alternatives, availability, cover codes | unchanged |
| Type counts | `fm_member_type()` returns `MCD_x` for non-takers under `M` alternatives; `fm_types` grows by one |
| Shifters | a new `delta_MCD_x[cell]`; `p2` `base_cal` stores it; `fm_apply_shifters()` must iterate over `names(delta)`, not the fixed type list |
| Calibration targets | **fails the identification test**: `MCD_x` counts under each HIU's observed alternative are about 0 (a non-taker's observed alternative puts them off Medicaid), so the target is zero and `delta_MCD_x -> -Inf`, which is `pi = 0` through the back door (and is the `fam_mcd_keep` problem again, in a different place) |
| Variant | an HIU-level "observed-alternative stickiness" intercept (a bonus to the base observed alternative, calibrated to a target fit rate) is the only variant that also touches the 0.25M **observed-on-Medicaid** part; it needs an external target for the strength of state dependence, which the data cannot supply. Not recommended now |

### Already tested and not adopted: segment intercepts (t7c cf2)

An ESI and an MCD intercept for exposed HIUs moved the Medicaid gain only from +0.47M to +0.41M. The cell-level shifters are not the
main driver; the mapping is.

## 3. Expected effect on the family-glitch Medicaid overshoot (arithmetic on t7c, conjecture)

Overshoot in the glitch test: +0.47M (t7c fwd), +0.48M (t3), +0.41M (cf2), +0.36M (rev) against CBO +0.1M: 3.6x to 4.8x. Decomposition:
observed Medicaid +0.25M, observed ESI +0.17M, observed uninsured +0.05M. Option A removes `(1 - pi)` of the non-taker part
(+0.17M + 0.05M = 0.22M, an upper bound because the observed-ESI group includes duals who stay `M`):

| pi | Medicaid gain (first order, premium loop and offers off) | multiple of CBO's +0.1M | uninsured response (CBO -0.4M; model -0.865M) |
|---|---|---|---|
| 1 (Session 14) | +0.47M | 4.7x | -0.865M |
| 0.5 | about +0.36M | 3.6x | about -0.78M |
| 0 | about +0.25M | 2.5x | about -0.70M to -0.65M |

(The uninsured number moves toward CBO because the 0.17M of children who leave ESI become uninsured instead of Medicaid; the 0.05M
observed-uninsured children are already counted as uninsured at observation and their change is within the mixture.) The remaining
0.25M, the pub children **observed on Medicaid** whom the model still predicts on ESI in the base (within-cell heterogeneity), is
untouched by Option A; only a state-dependence term (Option C variant) or a different base calibration reaches it. So Options A and B
bring the overshoot from 4.7x to somewhere between 2.5x and 3.6x and **do not close it**. The report should say so and not claim a fix.
Second-order effects (premium loop, offers, the family-glitch `exposed` segment) are not sized here.

Plausibility flag: at `pi = 0` a Medicaid-eligible child who loses employer coverage becomes uninsured. Kids' Medicaid take-up
when the family loses ESI is high in practice, so `pi = 0` is an extreme bracket, not a central estimate; CBO's small +0.1M is better
read as "fewer Medicaid-eligible children in the families that exit" (t7c conjecture) than as zero take-up.

## 4. Bit-identity with Session 14 behind a switch

- New `cm_params()` field `pub_exit_takeup` (default `1`, validated, no environment variable; the explicit-constructor rule of Phase 1).
  The `pub_take` and `pub_exit_w` columns are always built (cheap), but every changed code path is guarded by
  `if (prm$pub_exit_takeup < 1)`: `fm_member_cover()`, `fm_member_type()`, `fm_oop_moments()`, `fm_type_counts()`, `fm_alpha()`. At `1`
  the old branch runs, so outputs are bit-identical, not merely within tolerance.
- Tests (unit, fast): (i) with `pi = 1`, `fm_member_cover`, `fm_member_type`, `fm_type_counts`, `fm_all_moments`, `fm_alpha` on the
  `test_core.R` toy HIUs and on a real-data slice equal the Session 14 outputs under `identical()`; (ii) a one-adult-one-pub-child
  HIU: `Q` cover gives `N_MCD = pi`, `W_UN = (1 - pi) wgt`, expected OOP as in the table; (iii) `check_defaults_identity.R` against
  `git archive` of main (Session 14 coverage and premiums) and `check_projection_identity.R`.
- The `fast = TRUE` projection path (R/13b) is unaffected at `pi = 1`. At `pi < 1` the family OOP decomposition (`E[A], E[U]`) no
  longer matches the cover codes (a `Q` member's cost mixes Medicaid and uninsured). `proj_hom_static_ok()` would **not** catch this by
  itself: `pub_exit_takeup` is the same in `prm26` and the year-t `prm`, so the fail-closed prm diff sees no difference. The change
  must add an explicit guard (`pub_exit_takeup != 1` forces the full rebuild) or, later, extend the decomposition (the `pi` part of a `Q`
  member's cost is linear in spending, so it fits the A-part, and the `(1 - pi)` part fits the U-part with weight `1 - pi`). Add a test
  that `proj_build(fast = TRUE)` at `pi = 0.5` falls back with a logged reason.

## 5. Interaction with the Phase 2 scenario-state code (`p2_design.md`, `p2_consensus_2026-11-28.md`)

1. **Cover codes are rebuilt from the scenario `mem`** (p2 section 1a: `fm_member_cover` "pure function of `mem`; recompute from
   scenario `mem`"). `pub_take` and `pub_exit_w` are *base-year observations* and must be copied from the base `mem`, not recomputed from
   scenario eligibility. Add them to the `build_scenario_state()` assertions (same pid order, `pub_take` unchanged); `Q` only arises where
   the scenario `pub` is still TRUE, so a member displaced from Medicaid (pub flips to FALSE) is no longer `Q`: she becomes `F`/`U` by the
   ordinary non-pub rule and the p2 shifter rule (Option A `base_cell` headline; B, C sensitivities) applies to her, exactly as before.
2. **Row-wise rebuild.** p2 recomputes moments, claims, type counts and the shifter matrix only for "changed HIUs" (any member's `pub`,
   `lawful` or `ptc_barred` differs). The new fractional covers are also row-wise (each HIU's own members), so the changed-row logic
   needs no change; at `pi < 1` the base `F$mom`, `F$tc` already include the `Q` mixture, and unchanged HIUs are bit-identical to base.
3. **`fm_apply_shifters(tc, cal, fam, prm)`** (p2 section 2) evaluates `sum_t N_t delta_t[cell]` on fractional counts; no new type, so
   `base_cal$F$cal$delta` keeps its four type vectors. (Only Option C would add a type and force the type loop over `names(delta)`.)
4. **Observed-alternative forcing in scenarios** (consensus decision 5): forcing is gated on scenario eligibility; under Option A the
   base-year observed alternative `F$oa$idx` is computed with the Session 14 cover (kept so the targets and the observed alternative of
   every HIU are the same objects), so p2 needs no change here.
5. **Phase 3 task 3 (blind Medicaid-loss test).** The pub-child treatment is part of the configuration to pre-register (D28). My
   recommendation: the primary test runs at `pi = 1` (the Session 14 configuration, since the fix has no external anchor yet), and `pi in {0.5, 0}` are
   labeled sensitivities reported beside it. `pi` is never tuned to the Medicaid-loss comparators. (Under a Medicaid-loss scenario
   the *displaced* adults and children are not `Q`; `Q` only touches the pub children who remain eligible and not enrolled.)
6. **`ptc_barred` (Switch B)** is independent: it changes `ptc_elig_m`, not covers.
7. **Order of work.** The code change touches R/07, R/08 (cover, type, moments, availability untouched, alpha) and R/09 only through `tc`;
   p2 edits R/07-11 as well, so this fix should be implemented **after** the Phase 2 branch merges, on top of
   `base_cal` / `fm_apply_shifters`, to avoid a conflict in `fm_member_cover` and `build_families`.

## 6. Pre-registered plan for the re-check (D28; to be fixed before any run)

Configuration: Session 14 (`config/s14.R`) with `pub_exit_takeup in {1, 0.5, 0}`; static, families only, glitch mode 1, base year 2026,
the same pipeline as `analysis/t7c_glitch_decomp.R`; comparator CBO 58313 (Medicaid/CHIP +0.1M, employer -0.6M, uninsured -0.4M,
nongroup +0.9M, outlays about $5.1B). Checks and thresholds, written before running:

1. `pi = 1` reproduces the Session 14 glitch numbers (+0.471M Medicaid, -0.865M uninsured, +1.142M nongroup, $9.28B) exactly.
2. Base-year fit at each `pi`: the family calibration converges; matched share of observed alternatives unchanged; predicted enrollment
   by type equals observed by construction; print `delta_MCD` by cell (before/after) and the MCD target reduction. Measure first: the
   weight of pub children by (observed on Medicaid / on both ESI and Medicaid / ESI only / uninsured) and by observed alternative, to
   replace the t7c 0.82 / 0.61 / 0.13M with a split that separates duals. This decides how much of the 0.17M is movable.
3. Medicaid gain falls monotonically as `pi` falls and lies within the first-order arithmetic of section 3 +/- 0.05M; uninsured response
   moves toward CBO. A Medicaid gain at `pi = 0` still above 0.30M means the observed-on-Medicaid part dominates and Option C-type
   heterogeneity is the next step; it does not license changing the fix to hit +0.1M.
4. Non-regression, reported not tuned: the refreshed 2026 perm_offers insured (+3.41M), employer (-3.50M), Medicaid (+0.50M), credit
   change; the projection-year Medicaid change; the benchmark response. Any change at `pi < 1` is disclosed beside the Session 14 value.
5. Adoption as a default requires a joint refit of beta, theta, kappa (D28) and an owner decision on `pi`; until then the switch stays off.

## 7. Open questions for the owner

- Source and central value of `pi` (child take-up on exit from employer coverage). A bracket is enough for a sensitivity; a default needs a source.
- Whether the +0.25M observed-on-Medicaid part (within-cell heterogeneity) is in scope for Phase 3 or deferred; only the state-dependence
  variant of Option C touches it, and it has no data anchor.
- Whether Option B's completeness (a "whole family on the marketplace" alternative) is worth +70% columns; I would defer until A is measured.
- Timing relative to Phase 2: implement after the `base_cal` / `fm_apply_shifters` merge (section 5, item 7).

## 8. Estimates (not measured)

Option A: about 150-250 lines (07, 08, tests), one 2.5 min family setup per `pi` for the base fit and one glitch run of about 9 minutes
per `pi` (t7c timing); Option B: about 3x that code and a roughly 1.5-2x slower family evaluation; Option C: small code, identification
unresolved.
