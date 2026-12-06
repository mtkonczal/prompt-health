# Phase 1, task 4: 1-homogeneous projection scaling, audit (Step 1)

Branch `p1-homog`, started at aa74f84 (Session 14 defaults, utility_form "2019").
Everything below was read from the code and checked on projection year 2027
(r = 1.012942, k = 1.012431, a = 1.021857) by running the existing full
`proj_build()` against the 2026 base objects (script output, not memory).

## What proj_build() does in year t, object by object

| Object | Year t vs 2026 | Source |
|---|---|---|
| Person file rows, order, pid | identical (checked by `identical(pid)`) | `proj_inputs` copies p26 |
| Weights `wgt` | change (age-sex reweighting, optional employment reweight) | 13_projection.R:99-103 |
| `hs_spend_1..16` | exactly r x 2026 (dev 2.2e-16) | :118 |
| `hs_prob_1..16` | identical (checked TRUE) | not touched |
| `pe_aca_magi_fpl_pct`, `fpl_proj_mkt` | x k_t | :120-121 |
| `pe_slcsp_tu`, benchmark (`bench_own`, `base21`) | x r_t | :119, :154, :159 |
| Income (`pe_disposable_income_hiu`, `magi`) | unchanged (2026 income-equivalent dollars) | not touched |
| Medicaid eligibility, `lawful`, offers, `pub`, `on_plan`, `h`, `is_o1/2` | identical (checked) | base-file columns |
| `tier_ded`, `tier_moop`, `esi_plan$D`, `esi_plan$M` | x r_t | :124-127 |
| `tier_c1`, `esi_plan$c1`, `family_multiplier`, `mcd_oop_share`, `spend_scale` | unchanged (rates and counts, not dollars) | |
| ESI worker contributions, affordability pct, schedules | change, but they enter premiums and eligibility, not the OOP moments | :133-138 |
| `hisim.pov_scale` option | 1/k_t (only used for `poverty_line_2025`, i.e. `magi_proj`, not the moments) | :149 |

## Moment inputs and homogeneity

Moments are functions of (spending draws, plan D/c1/M, family multiplier,
mcd share, uninsured rule).

1. Spending draws. Family `Sp` is redrawn each year with the same seed and
   the same `hs_prob`, so the same uniforms select the same states. Hence
   Sp_t = r x Sp_2026 up to one floating-point rounding (checked: max dev
   2.2e-16 of the ratio). Singles use the 16 states directly (S_t = r S_2026).
2. Plan designs. `oop(s, D, c0 = 1, c1, M)` is positively homogeneous of
   degree 1 in (s, D, M) at fixed c1. All plan dollar parameters scale by
   r_t (table above), so insured-plan OOP moments scale: e by r, v by r^2.
   Checked on singles (plans B, S, ESI: e ratio dev 7e-16 to 9e-16, v ratio
   dev 2e-14 to 3e-14 relative to r, r^2) and families (EF1 e dev 3e-15).
3. Medicaid. `mcd_oop_share * S` is linear in S, so it scales by r.
4. Claims (`cm_claims`, `fm_plan_claims`): E[S] - E[OOP], both scale by r.
5. **Uninsured cost does NOT scale by r alone** (the finding to report).
   `uninsured_cost()` (04_utility.R:96) is
   `paid + theta * c(fpl) * (S - paid)` with `paid = min(kappa(fpl) * S, cap)`.
   - The cap is `Inf` at defaults (`un_cap = c(Inf, 0)`), so no fixed-dollar
     parameter enters at defaults. (A finite cap, or `un_wealth`, would break
     homogeneity; the fast path guards on it.)
   - But kappa(fpl) = min(1, (k0 + k1 fpl/100)/spend_scale) and
     c(fpl) = min(1, fpl/400) depend on the FPL ratio, and fpl_t = k_t x fpl_2026.
     So the uninsured moments are r x (a row-specific factor g(fpl_t)) x the
     2026 spending moments, not r x the 2026 uninsured moments. Observed in
     2027: singles uninsured e ratio to 2026 ranges 1 to 1.0104 x r; families'
     UN alternative 1 to 1.0109 x r.
   - With cap = Inf the uninsured cost is exactly linear in S for a given
     HIU: cost = g(fpl) x S with g = kappa + theta c (1 - kappa). So it is
     rescalable exactly, but not by the scalar r.
6. Family moments mix the two. A family alternative's OOP is
   O = A + g_h U, where A (plan, self-only, Medicaid shares) is r-homogeneous
   and U is the spending of the uninsured members. The variance of O needs
   Cov(A, U). So per HIU and alternative the 2026 draws must be summarized by
   five numbers: E[A], E[U], E[A^2], E[A U], E[U^2]. Then in year t
   e = r (E[A] + g E[U]),  m2 = r^2 (E[A^2] + 2 g E[AU] + g^2 E[U^2]),
   v = max(m2 - e^2, 0) R/(R-1).
7. `av_our_pop` (plan AV on the privately insured) uses the reweighted
   population, so it moves slightly with weights. It enters the moments only
   when `prm$generosity` is on (generosity multiplier); default off. Guarded.
8. 2021 log utility is not homogeneous (the stored cost per draw enters a log
   with income that does not scale). The existing code already stops for it.

## Does exploiting homogeneity change empirical meaning?

Not if the uninsured piece is handled as in item 6: the fast path then
reproduces the full rebuild algebraically (verified in Step 3). Treating
all moments as r x 2026 moments would be wrong by up to ~1% on uninsured
moments and would change results; that variant is NOT implemented.

## Numerical-precision note on the 1e-10 criterion

Variances are O(1e7-1e9) dollars^2. One double rounding is ~1e-16 relative,
i.e. ~1e-8 to 1e-7 absolute, in both the full and fast paths, and
`v = E[O^2] - e^2` loses further digits to cancellation. So an absolute
1e-10 bound is not attainable for v by any reordering of the arithmetic.
Step 3 therefore reports max abs diff and max relative diff; the pass
criterion used is max abs < 1e-10 for e and claims, and relative < 1e-10
(floor 1 dollar^2) for v. See the test file.

## Where the 2027 build time goes (full path, single R process)

build_plan_designs 0.3 s | build_singles 0.25 | cm_oop_moments 0.09 |
build_families 1.8 | **fm_all_moments 10.6** | fm_type_counts 1.0 |
**fm_claims_all 2.6** | total proj_build 17.3 s (22.4 s wall incl. start-up),
peak RSS 2.58 GB in a process that already holds the 2026 objects (0.96 GB
before the build). The two bolded steps are what the fast path removes.

## Other findings for the reviewer

- The worktree has `data/data -> <main>/data` (symlink created inside a real
  `data/` directory), not `data -> <main>/data`. I ran with
  `HISIM_BASE_FILE=data/data/processed/base_file/asec2026_persons_v4.rds` and
  read `references/`, `pgm_r/output` and `data/raw` projection inputs from the
  main checkout (read-only). Nothing was written into `data/`.

## Steps 2-3: implementation and verification (run results)

Implementation: `R/13b_projection_fast.R` (decomposed 2026 moments, guards) and
`proj_build(inp, S26, F26, fast = TRUE, hom = NULL)` in `R/13_projection.R`
(`fast = FALSE` is the original full rebuild). `proj_inputs()` now also returns
`prm26` so the guards can compare year-t parameters with 2026. The 2026
decomposition is cached per session (about 10 s once) and is itself checked: its
recombination at 2026 must reproduce `F26$mom` (deviation tolerance 1e-9).

Agreement, fast vs full, `test_homogeneity.R` (years 2027 and 2028, full data):

| Quantity | 2027 | 2028 |
|---|---|---|
| Singles e, max abs (all plans, un, mcd) | 5.5e-12 | 4.5e-12 |
| Singles v, max abs / rel to second moment | 8.6e-8 abs / 1.4e-15 | 8.8e-8 abs / 1.3e-15 |
| Family e, max abs | 5.8e-11 | 4.4e-11 |
| Family v, rel to second moment | 7.7e-15 | 7.1e-15 |
| Family claims (21 vectors), max abs / rel | 3.1e-10 / 4.0e-13 | 2.6e-10 / 8.9e-13 |
| eval_both choice probs, abs (singles / families) | 2.0e-15 / 7.0e-14 | 4.4e-15 / 7.6e-14 |
| eval_both R, abs | 0 (baseline), 2.2e-16 (aligned) | 4.4e-16, 6.7e-16 |
| Modeled enrollment (persons) abs | 2.8e-14 | 2.8e-14 |

Aligned settings tested: no constants, and MCD +400 / MKT -250 (2026 income-equivalent
$/yr). Floors: claims and family e sit at 1e-10 absolute only up to double
rounding (values are 1e5 to 1e6 dollars), so claims are tested relative (< 1e-11);
v relative to the second moment e^2 + v. Everything passed.

Time and memory, 2027-2029, one R process each, `/usr/bin/time -l`:

| | full | fast |
|---|---|---|
| proj_build per year | 17.2, 16.6, 16.6 s | 12.7 (incl. one-off 10 s decomposition), 2.7, 2.7 s |
| 3 years wall | 54.2 s | 21.9 s |
| max resident set | 2.92 GB | 2.44 GB |
| peak memory footprint | 3.14 GB | 3.11 GB |

The base process already holds the 2026 objects (about 1 GB). The speed gain is
about 6x per year. The memory gain is modest (about 0.5 GB of RSS): the fast
path removes the per-year O matrices, but the one-off 2026 decomposition has the
same transient peak as one full year, so the footprint peak is unchanged unless
the decomposition is computed during 2026 setup, before other large objects exist.

Suites: test_core, test_generosity, test_generosity_csr, test_transition all pass.
