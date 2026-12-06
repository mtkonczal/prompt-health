# Phase 4 T2a reporter sensitivity: w = 0 for ptc_reporter units

Run 2026-11-29 on p4-t2a (lead's step 3). New default-TRUE parameter `esi_passthrough_reporters` (FALSE = no wage gain for ptc_reporter units; only read when `esi_passthrough` is TRUE); scripts take a third argument `norep`; cost run with `HISIM_ESI_PASSTHROUGH_REPORTERS=0`. Reason: 2.36M weighted persons have w > 0 and ptc_reporter TRUE, and for reporters fpl_proj is CMS-mapped and the reporter flag overrides the 9.96% firewall. Gates rerun after the parameter was added: test_params, check_defaults_identity (new) IDENTICAL, test_esi_passthrough pass. One R process at a time. No refit.

**Split of the 2.36M** (persons in units with w > 0 that are reporters): singles 164,595 (0.5% of single holders with w > 0); family HIUs 2,195,712 (1.9% of family HIUs with w > 0). So 93% are family HIUs.

## Result (pt = the committed T2a runs; norep = reporters get w = 0)
| | flat pt | flat norep | size_mean pt | size_mean norep |
|---|---|---|---|---|
| 60437 offers lost (M) | 2.142 | 2.146 | 2.230 | 2.234 |
| 60437 employer (M) | -2.992 | -2.998 | -2.973 | -2.979 |
| 60437 marketplace (M) | +6.199 | +6.209 | +6.330 | +6.341 |
| 60437 insured (M) | +3.485 | +3.491 | +3.545 | +3.552 |
| 60437 Medicaid (M) | +0.470 | +0.470 | +0.378 | +0.379 |
| entrants (M) | 6.206 | 6.217 | 6.338 | 6.350 |
| entrants above 400% FPL (M) | 1.976 | 1.977 | 2.093 | 2.094 |
| total cost ($B/yr) | 46.48 | 46.58 | 46.90 | 46.99 |
| cost above / below 400% ($B) | 11.73 / 34.75 | 11.73 / 34.84 | 12.38 / 34.52 | 12.38 / 34.61 |
| S.3385 offers lost (M) | 0.849 | 0.850 | 0.883 | 0.885 |

## Reading
Excluding reporters changes nothing material: offers lost +0.004M, above-400 entrants +0.001M, cost +$0.1B (0.2%), against the T2a effect of -0.56M offers lost and -$3.3B cost. The reporter flag is therefore not driving the T2a results; reporters are credit-eligible by the reporter rule whatever their income, so extra w moves their credit little. The flag from the results note (2.36M reporter persons with w > 0) is closed as a sensitivity: no change to the T2a conclusion. Default stays reporters-get-w (TRUE).
