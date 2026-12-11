# Phase 3 D82a results

The amended Tier 1 specification cleared all six gates. The four parameters were locked in `ccbdbc5` and the D80 and D81 protocols in `5e38760`, before any historical backcast. The config SHA-256 is `9ce8923c31f9dd19804271a61c7c914725ebfe8c8535bb1af21aecc78375d079`. [Frozen config](../../../choice_model/config/v02_literature.R) · [Digest](../../../choice_model/config/v02_literature.sha256)

## Amended literature fit

| Gate | Model | Registered comparison |
|---|---:|---:|
| CommCare $39 monthly increase | −26.999820% | −27% to −24% |
| Pooled Tebaldi $120 annual increase | −5.000447% | −5.684050% ±1 pp |
| Tebaldi absolute 26–37 minus absolute 56–64 | +1.738387 pp | Greater than zero |
| Offers, 0–49 | −0.813300 | −0.943836 to −0.682764 |
| Offers, 50–499 | −0.261900 | −0.363036 to −0.160764 |
| Offers, 500+ | −0.122700 | −0.215212 to −0.030188 |

Common beta is **58.6222265538123**. The three offer slopes are **0.000797028345**, **0.000613321355**, and **0.000475384979** per dollar. Theta is fixed at 0.025 and both Marketplace nest parameters at 0.50. The scalar solver completed at the declared boundary and interval tolerances without an evaluation cap. The solution lies close to the CommCare lower bound. The offer-block loss is 6.75 × 10⁻¹⁵. The scaled Jacobian has rank four and condition number 3.58. [Parameters](../../../results/validation_v2/tier1_parameters.csv) · [Jacobian](../../../results/validation_v2/tier1_jacobian.csv)

The five individual age-bin changes are −5.8892%, −5.3807%, −5.6681%, −4.0232%, and −3.7489%. All five miss the original age-specific bands, which are reported as diagnostics under D82a. The national $120 nominal shock and fixed diagnostic enrollment weights yield the transported target. Worker ESI take-up elasticity is −0.08452 and child crowd-out is 53.76%, both inside their diagnostic ranges. R_base is 1.046848 against the CMS incurred-claims comparator of 0.8420. The ratio comparison retains differences in the basis of claims, the 2024/2026 premium vintage, and the weights and population. [All moments](../../../results/validation_v2/tier1_elasticities.csv) · [Prior Option A results](phase3_tier1_fit_2026-12-10.md)
