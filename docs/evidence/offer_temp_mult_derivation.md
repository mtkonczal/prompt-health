# Temporary-policy employer response: agreed v0.2 method (2026-12-13)

This replaces an earlier draft of this file. That draft's restart-cost term charged the firm twice (it gave up coverage forever *and* paid to restart) and pushed its result (0.23) below what its own model allows. The Lead session and an independent Researcher agent agreed on the method below. Nothing has been rerun.

## What the parameter does

`offer_temp_mult` scales the employer offer slope for a temporary policy (`eo_kappa()`, `11_employer_offers.R:393`). Only `eptc_temp` (enhanced credits through 2028) uses it. The current value, 0.4, is the ratio of the pre-v0.2 kappas, which were fit to CBO S.3385 and CBO 60437. It has to go.

## Theory

Take a firm that offers coverage. Offering gives it a yearly advantage $a$. Its effective discount rate is $\rho = r + \delta$, where $r$ is the hurdle rate and $\delta$ the firm exit hazard. A subsidy raises the value to workers of *not* being offered coverage by $g$ per year.

| | Present value of dropping |
|---|---|
| Permanent policy | $(g-a)/\rho - F_d$ |
| Lasts $T$ years, drop can't be undone | $[(1-e^{-\rho T})g - a]/\rho - F_d$ |
| Lasts $T$ years, can restart at cost $F_s$ | $(1-e^{-\rho T})(g-a)/\rho - F_d - e^{-\rho T}\min(F_s, a/\rho)$ |

The first two rows share the same intercept, $-a/\rho - F_d$. So the ratio of the temporary to the permanent shift in the offer index is exactly

$$m_h = 1 - e^{-\rho T},$$

whatever the values of $a$, $F_d$ or $g$. Since $g$ drops out, there is no need to guess it.

The restart option can only make dropping more attractive. So theory puts $m$ between $m_h$ and 1: firms respond least to a temporary subsidy when dropping is irreversible, and fully when switching is free. In a calibrated static logit, the base intercept already prices whatever drop and restart options exist at $g = 0$, so the restart branch can't be cleanly separated. v0.2 therefore uses $m_h$ and leaves reversibility to a v0.3 dynamic employer module.

There is no policy-change hazard and no extension probability ($p = 0$, the statute as written). Adding them would discount the permanent policy as well and double count.

## v0.2 rule

$$m_s = 1 - \exp\big(-(r + \delta_s)\,T\big), \quad r = 0.122,\; T = 3$$

| Input | Value | Source |
|---|---|---|
| $r$ | 12.2% real | Poterba and Summers (1995), Fortune 1000 CEO survey |
| $\delta_s$ | Employment-weighted firm death rate by *initial* firm size, pooled 2017-2022 | Census BDS API: `FIRMDEATH_EMP / EMP` by `EMPSZFII` |
| $T$ | 3 | S.3385 as CBO scored it: 2026-2028 |

| Model bin | BDS bins | $\delta_s$ | $m_s$ (T = 3) |
|---|---|---|---|
| lt25 | 1-19 | 5.47% | **0.411** |
| s25_99 | 20-99 | 3.25% | **0.371** |
| s100_999 | 100-999 | 1.53% | **0.338** |
| s1000p | 1000+ | 0.13% | **0.309** |

`offer_temp_mult` becomes a named 4-vector, and `eo_kappa()` already multiplies element by element. The Lead re-ran the BDS pull and got the same rates.

Fortune 1000 hurdle rates carry little exit risk (0.13% at 1000+), so adding $\delta_s$ mostly adjusts small firms. It is not a material double count.

**The new values land near the old 0.4.** What changes is where the number comes from, not the result. Because the values are preregistered before any rerun, the closeness is a coincidence, not a fit.

## Reporting

Present `eptc_temp` as:

- **Headline:** $m_s$.
- **Sensitivities, fixed in advance:**
  - $T = 2$ (0.22-0.30)
  - $r$ alone (0.31)
  - firm-weighted $\delta$ (small firms 0.46)
  - $m = 1$, temporary treated like permanent: ESI −7.3M, insured +3.2M
- **Diagnostic only:** offers frozen ($m = 0$), which theory rules out.

Label the employer comparison: *"inherits the permanent offer slope, which is about 2.1× CBO; not an independent test of temporariness."* Report the miss plainly. Do not tune the permanent slope to CBO.

A rough interpolation between the two saved L runs (not a model run) gives ESI ≈ −1.3M − 1.26 × offers lost. At $m_s$, expect ESI of about −3.8M against CBO's −2.1M, with insured near +3.9M.

## Preregister before running `eptc_temp`

- the formula
- $r = 0.122$
- the $\delta_s$ table and its size mapping
- $T = 3$, $p = 0$
- $m = (0.411, 0.371, 0.338, 0.309)$
- the sensitivity list above

A rerun takes about 10 minutes on L alone, or about 30 minutes with the sensitivities.

## Agreed workflow (Lead and Researcher, 2026-12-13)

1. **Preregister a non-CBO θ rule before computing anything with θ free.** No literature value maps onto θ, so the rule is:
   - **Joint branch:** fit β and θ jointly on CommCare, pooled Tebaldi and the age gradient. Use it only if θ's profile 95% interval lies inside [0, 1] and excludes both bounds, and the condition number is below a threshold fixed in the preregistration.
   - **CMS pin otherwise:** pin θ to the CMS pool loss-ratio moment (the D83 procedure, which gave 0.0081 before). A corner fit also sends us here.
   - Expect the pin, since both studies mainly move β, and say so in the preregistration.
2. **Code:**
   - Let `offer_temp_mult` be length 1 or a vector with exactly `names(offer_kappa_size)`, in the same order. R multiplies by position, so the guard at `00_params.R:758` must check `identical(names(...))`.
   - Add a `test_params.R` case: a vector with the right values but its names reordered must fail.
   - Set m = (0.411, 0.371, 0.338, 0.309).
   - Update `v02_literature.sha256`, regenerate the v0.2 fixture, and run the fast tests.
   - The only other use of `offer_temp_mult` is `eo_kappa()` (grep checked).
3. **Tier 1 refit at the new θ.**
   - Under the joint branch, steps 1 and 3 are one fit.
   - Hold the offer slopes fixed and check the three AFG gates in `tier1_target_spec.csv`. If any gate fails, refit the slopes as well; m_s still applies to whatever slopes come out.
4. **Rerun once on L:**
   - **Scorecard:** about 2.8 hours, of which the public option takes about 2.
   - **Validation rows:** rerun the historical tests and the Tier 1 and Tier 2 backcast rows, so the report doesn't mix model builds.
   - **2027 forecasts:** the frozen bets stay graded as made. The new-L forecasts are reported as ungraded.
   - **Calibration A:** mark it retired/stale.
5. **Optional, decide before running:** one extra `eptc_temp` run at the old θ with the new m (about 6 minutes) separates the effect of m from the effect of θ.

## Sources

- Poterba, J. and L. Summers (1995), "A CEO Survey of U.S. Companies' Time Horizons and Hurdle Rates," Sloan Management Review: https://sloanreview.mit.edu/article/a-ceo-survey-of-us-companies-time-horizons-and-hurdle-rates/
- U.S. Census Bureau, Business Dynamics Statistics, API `timeseries/bds` (2017-2022): https://www.census.gov/programs-surveys/bds.html
- Background only, not used in the rule: Craig (2021) on employer insurer-switching costs; AHRQ MEPS-IC RF #54 (small-firm offer rates flat 2019-2024); CBO firm module structure (`hisim2_spec/02_employer_offers.md` §3.5).
