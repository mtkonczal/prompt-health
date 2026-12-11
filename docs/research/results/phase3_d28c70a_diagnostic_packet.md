# Owner review diagnostic packet on d28c70a

December 10, 2026. This exploratory check advances the unresolved Phase 3 Tier 1 gate in `PROJECT_STATE.md`. Its stop rule is to complete all 48 profile rows and both audits, then verify the reported results and stop. The diagnostic changes only evaluation inputs and tabulations. It uses the frozen 2026 person file, the Phase 2 statutory schedule, and the model at commit `d28c70a`. [Standalone runner](../../../choice_model/validation_v2/01b_diag_d28c70a.R)

## 1. Shared beta profile

Arm A solves the full-pool premium-factor-one equation `eval_both()$R = 1.0267` for each shared beta. The absolute ratio tolerance is 0.0000002. Arm B holds theta at 0.008, 0.025, and 0.050. Each evaluation recalibrates the baseline shifters using the existing procedure. Worker ESI take-up and child crowd-out use the same diagnostic definitions as the Tier 1 results. The age contrast is the response for ages 62–64 minus the unweighted mean of the three younger bins. In the CSV, demand columns are percentage changes, the contrast is in percentage points, and worker take-up and child crowd-out are decimal elasticities and ratios. A finite grid checks the specified points and provides numerical evidence about the response shape between those points. [Exact profile](../../../choice_model/output/phase3-d28c70a-diagnostic/beta_profile.csv)

All 12 Arm A evaluations reached the pin with positive theta between 0.007846875 and 0.009094424. The largest absolute residual was 1.04e-07. No Arm A point or Arm B point met all six household bands. At the pin, the youngest two bands passed at 0 of 12 and 0 of 12 points respectively. Across all 48 evaluations, the two youngest age bands missed every time. The strongest responses in these bands were −6.764% and −6.199%, compared with minimum required magnitudes of 7.036% and 6.383%. No point met more than two of the six household bands. This is a grid result.

### Arm A results

| Beta | Theta | R0 | CommCare % | 26–31 % | 32–37 % | 38–43 % | 56–61 % | 62–64 % | Worker elasticity | Child crowd-out % |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 35.00000 | 0.008109696 | 1.026700000 | −20.020457 | −4.584446 | −4.207947 | −4.283341 | −3.112910 | −2.918385 | −0.061265 | 52.948615 |
| 40.00000 | 0.007895995 | 1.026700001 | −21.826841 | −4.914385 | −4.509881 | −4.609203 | −3.347466 | −3.152454 | −0.067000 | 53.122391 |
| 45.00000 | 0.007846875 | 1.026699998 | −23.428791 | −5.202423 | −4.775937 | −4.903081 | −3.555721 | −3.360050 | −0.072220 | 53.317629 |
| 50.00000 | 0.007880605 | 1.026699997 | −24.849331 | −5.453393 | −5.010935 | −5.170135 | −3.741626 | −3.544792 | −0.076944 | 53.531460 |
| 55.00000 | 0.007960852 | 1.026700000 | −26.110871 | −5.672161 | −5.219464 | −5.414405 | −3.908183 | −3.709668 | −0.081196 | 53.753285 |
| 57.58087 | 0.008016223 | 1.026700000 | −26.706659 | −5.773946 | −5.318182 | −5.532694 | −3.987420 | −3.787818 | −0.083219 | 53.867388 |
| 60.00000 | 0.008076294 | 1.026700001 | −27.233958 | −5.863104 | −5.405846 | −5.639236 | −4.057851 | −3.857125 | −0.085018 | 53.972582 |
| 65.00000 | 0.008225388 | 1.026700006 | −28.236830 | −6.029908 | −5.573821 | −5.847448 | −4.192596 | −3.989249 | −0.088460 | 54.181598 |
| 70.00000 | 0.008405849 | 1.026700025 | −29.135277 | −6.175590 | −5.726385 | −6.041284 | −4.314214 | −4.107901 | −0.091575 | 54.377980 |
| 75.00000 | 0.008613315 | 1.026700053 | −29.942852 | −6.302675 | −5.865914 | −6.222479 | −4.424378 | −4.214791 | −0.094408 | 54.564078 |
| 80.00000 | 0.008843884 | 1.026700104 | −30.671121 | −6.413332 | −5.994351 | −6.392437 | −4.524483 | −4.311490 | −0.097002 | 54.744129 |
| 85.00000 | 0.009094424 | 1.026700000 | −31.329967 | −6.509496 | −6.113305 | −6.552342 | −4.615651 | −4.399430 | −0.099394 | 54.921690 |

### Arm B age-contrast results

Raising theta from 0.008 to 0.050 changed the oldest-minus-younger contrast by 0.201 to 0.358 percentage points across the beta grid. At beta 57.58087 the model contrast widened from 1.754 to 2.066 points, against 3.799 points in the published Tebaldi targets. At that beta the implied R0 rises from 1.026681 to 1.076031. The exact profile CSV includes each age response, worker take-up, child crowd-out, and R0 for all 36 fixed-theta evaluations.

| Beta | Gap at theta 0.008 | Gap at theta 0.025 | Gap at theta 0.050 | Change from 0.008 to 0.050 |
|---:|---:|---:|---:|---:|
| 35.00000 | 1.439681 | 1.524108 | 1.640470 | 0.200789 |
| 40.00000 | 1.525939 | 1.623393 | 1.758107 | 0.232168 |
| 45.00000 | 1.601395 | 1.710490 | 1.861445 | 0.260050 |
| 50.00000 | 1.667546 | 1.786717 | 1.951409 | 0.283863 |
| 55.00000 | 1.725987 | 1.853595 | 2.029396 | 0.303409 |
| 57.58087 | 1.753655 | 1.884992 | 2.065537 | 0.311882 |
| 60.00000 | 1.778274 | 1.912743 | 2.097173 | 0.318899 |
| 65.00000 | 1.825691 | 1.965617 | 2.156593 | 0.330903 |
| 70.00000 | 1.869104 | 2.013304 | 2.209282 | 0.340178 |
| 75.00000 | 1.909021 | 2.056508 | 2.256477 | 0.347456 |
| 80.00000 | 1.945737 | 2.095694 | 2.299079 | 0.353341 |
| 85.00000 | 1.979434 | 2.131199 | 2.337760 | 0.358326 |

## 2. Tebaldi estimand

The fitter delegates to `tier1_household_moments()` in `tier1_household.R`. The five age bands are inclusive and use each covered member’s own age and CPS weight. The original Tebaldi tabulation has no FPL or subsidy-eligibility filter. Marketplace enrollment includes `mB`, `mS`, `mG`, and the Marketplace portions of the mixed alternatives. The family charge is $120 multiplied by the number of Marketplace members in that alternative. This includes any covered children. A mixed alternative excludes the ESI member from the count. Gross premiums, dollar credits, CSR, choice availability, and employer offers remain fixed within each shock. [Exact fitter and helper code](../../../choice_model/output/phase3-d28c70a-diagnostic/tebaldi_exact_code.txt)

Tebaldi’s published Table 3 is a $120 annual increase across Marketplace plans at fixed insurer decisions. Section 2.2.1 limits the enrollee data to ages 26–64 with subsidies and without dependent children. Section 2.2.3 constructs potential buyers using ACS uninsured and privately insured observations. The 138–400% FPL diagnostic filters the reporting universe on projected FPL and the model’s PTC eligibility flags. The companion variant excludes modeled minors in the HIU, a proxy for the paper’s dependent-child restriction. Both variants keep the US model population and price shock. [Tebaldi, sections 2.2.1, 2.2.3 and Table 3](https://www.pietrotebaldi.com/uploads/8/1/3/6/81364040/restud_2025_92.pdf)

The inflation variant uses the 2026 first-half U.S. all-items CPI-U index of 330.724 divided by the equal-weight mean of the 2014–2017 annual indexes (236.736, 237.017, 240.007, and 245.120). The resulting charge is **$165.555147672284 per year**. The unit variants also test $120 per Marketplace adult aged 19+ and $120 once per HIU with Marketplace coverage. Results give the weighted baseline and shocked counts for singles, families, and both combined. The family-beta sweep holds single beta and theta at their specified values and recalibrates only family shifters. [BLS CPI-U series CUUR0000SA0](https://data.bls.gov/timeseries/CUUR0000SA0) · [BLS semiannual indexes](https://www.bls.gov/regions/mid-atlantic/data/ConsumerPriceIndexAnnualandSemiAnnual_Table.htm) · [Exact estimand comparisons](../../../choice_model/output/phase3-d28c70a-diagnostic/tebaldi_estimand.csv)

| Sample or charge | 26–31 | 32–37 | 38–43 | 56–61 | 62–64 |
|---|---:|---:|---:|---:|---:|
| As run, national | −5.774103% | −5.318282% | −5.532908% | −3.987322% | −3.787615% |
| As run, singles | −5.989604% | −5.774081% | −6.554399% | −3.601816% | −3.579122% |
| As run, families | −5.352133% | −4.980291% | −5.008818% | −4.229365% | −3.907598% |
| 138–400% FPL and subsidy eligible | −5.791426% | −4.828535% | −5.180548% | −3.818897% | −3.803365% |
| Eligible, no modeled minor | −6.192813% | −5.807076% | −5.966857% | −4.085201% | −3.797759% |
| CPI-U equivalent | −7.947431% | −7.308622% | −7.628136% | −5.528518% | −5.274167% |
| $120 per Marketplace adult | −5.654740% | −5.110203% | −4.960332% | −3.959923% | −3.778077% |
| $120 per HIU | −5.131900% | −4.315099% | −4.077511% | −3.078524% | −3.126298% |

### Separate family beta

At fixed single beta and theta, the combined 32–37 response rises in magnitude from 5.318% at the shared reference to 6.082% at family beta 128. Every tested point misses the required 6.383% minimum magnitude. Ages 26–31 move from −5.774% to −6.082%, and ages 62–64 move from −3.788% to −4.220%. Single-HIU predictions reproduce their original response at every family beta. The sweep checks the listed family betas without retuning the pool or selecting a new configuration.

| Family beta | 26–31 | 32–37 | 38–43 | 56–61 | 62–64 |
|---:|---:|---:|---:|---:|---:|
| 35.00000 | −5.394208% | −4.739321% | −4.788580% | −3.414040% | −3.244349% |
| 45.00000 | −5.591522% | −5.040091% | −5.149673% | −3.708777% | −3.532121% |
| 57.58087 | −5.774103% | −5.318282% | −5.532908% | −3.987322% | −3.787615% |
| 65.00000 | −5.855238% | −5.446653% | −5.733743% | −4.114087% | −3.895341% |
| 75.00000 | −5.939178% | −5.591780% | −5.982289% | −4.251458% | −4.002575% |
| 85.00000 | −5.997996% | −5.713543% | −6.209111% | −4.359499% | −4.077258% |
| 105.00000 | −6.058935% | −5.909551% | −6.606992% | −4.517605% | −4.166164% |
| 128.00000 | −6.081673% | −6.082404% | −6.986143% | −4.646325% | −4.220221% |

## 3. R0 and theta decomposition

The model table holds shared beta at 57.58087. `Rstd` replaces CSR silver with ordinary silver at the same choice probabilities. `L` divides incremental CSR claims by gross reference premiums for silver, including mixed-family silver. The allowed ratio and full-pool implied AV use the same on- and off-exchange choices, weights, and covered members as `eval_both()`. The Marketplace-only implied AV excludes off-exchange claims and spending. Both implied AV measures are ratios of weighted aggregate claims to weighted aggregate spending. [Model decomposition](../../../choice_model/output/phase3-d28c70a-diagnostic/pool_decomposition.csv)

| Theta | R0 | Rstd | L | Allowed / premium | Full-pool implied AV | Marketplace-only implied AV |
|---:|---:|---:|---:|---:|---:|---:|
| 0.00000 | 1.017244634 | 0.907582222 | 0.246183783 | 1.328868371 | 0.765496911 | 0.787524283 |
| 0.00806 | 1.026750532 | 0.916521803 | 0.247437120 | 1.339165871 | 0.766709005 | 0.788629777 |
| 0.02500 | 1.046843978 | 0.935420255 | 0.250020945 | 1.361122226 | 0.769103581 | 0.790773248 |
| 0.05000 | 1.076031335 | 0.962969079 | 0.253580647 | 1.393401585 | 0.772233466 | 0.793474292 |

Using the midpoint decomposition of `R0 = (allowed / premium) × AV`, the allowed-to-premium component accounts for 84.4% of the rise in R0 from theta 0 to 0.050. Implied AV in the full pool rises by 0.67 percentage points over that interval.

### CMS filing reconciliation

| Worksheet | Field | Definition | Reported dollars |
|---|---|---|---:|
| 1 | `EXP_CLM` | Allowed claims | 145,900,365,182.77 |
| 1 | `EXP_CLM_IN` | Incurred claims | 119,647,877,034.93 |
| 1 | `EXP_PRM` | Earned premiums | 142,103,300,673.48 |
| 2 | `EXP_TAC` | Allowed claims | 145,312,181,283.68 |
| 2 | `EXP_MMBR_CST_SHR` | Member cost sharing | 21,936,914,382.76 |
| 2 | `EXP_CSR` | Reported cost sharing paid on members’ behalf | 374,502,690.52 |
| 2 | `EXP_REINS` | Net reinsurance | 4,035,898,709.86 |
| 2 | `EXP_INC_CLM` | Incurred claims | 118,964,865,500.39 |
| 2 | `EXP_TP` | Earned premiums | 141,526,410,112.85 |

The two Worksheet 1 ratios are **1.02672045259535** and **0.841978169879763**. The 11,802 Worksheet 2 plan rows from the same filing keys give **1.02674957393331** and **0.840584209021641**. Worksheet 2 subtracts member cost sharing, reported CSR, and net reinsurance from allowed claims to calculate incurred claims. The identity reconciles to **$0.15** across the matched rows, with a largest absolute plan residual of **$0.09**. Risk adjustment is a separate field and does not enter either simple ratio. [Exact field totals](../../../choice_model/output/phase3-d28c70a-diagnostic/urrt_fields.csv) · [Ratios and identity residuals](../../../choice_model/output/phase3-d28c70a-diagnostic/urrt_ratios.csv) · [CMS Worksheet 1 instructions](https://www.cms.gov/files/document/unified-rate-review-instructions.pdf#page=14) · [CMS Worksheet 2 instructions](https://www.cms.gov/files/document/unified-rate-review-instructions.pdf#page=24)

`EXP_CSR` is zero in 11,750 of the matched plan rows. The remaining 52 sum to **$374.50 million**, or **0.2646 percentage points of earned premium**. Arkansas accounts for $257.85 million. Under the CMS accounting definition, insurer-financed CSR stays in incurred claims through lower member cost sharing. Reported CSR payments are deducted. The PUF records reported values and does not establish the payer or the source of those nonzero entries. The separate CSR, reinsurance and vintage differences matter when comparing the CMS incurred ratio with PROMPT’s claims ratio. [CSR by state and exchange flag](../../../choice_model/output/phase3-d28c70a-diagnostic/urrt_csr_by_state_exchange.csv)

## Reproduction and stop

Use one R process from the repository root on `d28c70a`. Use a new output directory for a complete run. The audited run reused completed rows and both standalone audit tables after a runtime restart. The first two Arm A roots used Brent’s method. The remaining roots start from local secants and accept only a direct model evaluation within the same tolerance.

```sh
OMP_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1 Rscript   choice_model/validation_v2/01b_diag_d28c70a.R   choice_model/output/phase3-d28c70a-reproduction
```

The profile completed with exit status 0. The final checks verified 12 pinned points, 36 fixed-theta points, 195 estimand rows, and the pool accounting identities. Work stopped at this packet, before a configuration lock or Tier 2 run. [Input SHA-256 hashes](../../../choice_model/output/phase3-d28c70a-diagnostic/input_sha256.txt)
