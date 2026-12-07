# Step 3 C1 results (run_step3_c1.R, prereg fc1888d; 19.9 min, exit 0; the first pass crashed in reads (my bug), and this is the clean full rerun)

## Checks (results/step3_c1_2026-12/c1_checks.csv): all pass
- s14 A0 reproduces PhaseB_main_dual25 (36 cols): 5.0e-14.
- s14 A4 perm reproduces PhaseB_perm_offers (36 cols): 5.0e-14.
- A1 / A13, both presets:
  - tables identical except magi_proj on 737 changed HIUs;
  - fm_premiums identical on the 25,219 unchanged;
  - changed credits = hand formula (max dev 7.3e-12).
- Seeds: the builder's default seed is identical to the saved v5_notrim (columns identical(); metadata all.equal at tolerance 0).
- Vintage: plain d72 at beta 1.05e-3 needs theta 0.025657 (R0 1.035014); 2 calibrations.

## Decomposition of L (adult 19+ uninsured rise; v4; c1_decomp.csv)
| | s14 | d72 | prior share |
|---|---:|---:|---|
| L (A0) | +0.267 | **+0.369** | prior 0.28-0.45 ✓ |
| A1 effect (credit held), L - L_A1 | 0.147 (55%) | **0.071 (19%)** | 35% (20-55%): d72 below range |
| A3 effect (premium held) | 0.109 (41%) | **0.123 (33%)** | 10% (0-25%): above range; sign as predicted |
| A1+A3 joint | 0.234 (88%) | **0.188 (51%)** | |
| Interaction (joint - sum) | -0.021 | -0.006 | small |
| R2 bound (no parents-nongroup alternative) | | **1.5% (0.007M)** | 15% (0-35%) ✓; far below the 30% line |
| Channel 2 residual, L - joint - R2 | | **0.175 (47%)** | 40% (20-60%) ✓ |
| A4 offers increment, adult 19+ (none vs perm, mk_family_alt FALSE) | +0.029 | **+0.001** | < 0.3 ✓ |

## Reads, d72 A0 (c1_r1.csv, c1_r2_r3.csv)
**Mass.** Adults in HIUs whose adult UN mass rises: +0.435M gross. Net across family adults: +0.313M. Single adults: +0.056M (premium loop).

**Where the gross UN mass comes from.** MKT -0.273, OFF -0.169.
- FPL band: <100 0.009, 100-250 0.202, 250-400 0.125, >400 0.100.
- Nongroup N (mS, base): 0 0.038, 1 0.025, 2 0.059, 3+ 0.314.
- Credit before -> after:
  - credit -> credit 0.203 (the credit stays but shrinks; channel 1 / unbundling)
  - nocredit -> nocredit 0.218 (mostly above 400% FPL)
  - credit -> nocredit 0.014
- Children: MCD-only 0.343, dual 0.036, no child move 0.056.

**R2 / R3.**
- Parents-nongroup alternative available for 98.5% of the mass.
- It beats UN for only 36%. Mean V(best) - V(UN) = -$1,888.
- WTP: mean $7,263 vs net premium $9,151; WTP below net premium for 64%. This supports unbundling.
- Flag: 87% of the mass is in mk_family_alt (k-variant) HIUs. R2 and R3 use the non-composite utilities, so the composite's own pricing (channel 3's second half) is not audited here.

**Side note (not pre-registered).** Without the k-variant (A4_none, mk_family_alt FALSE), the adult 19+ rise is +0.902 (d72) and +0.498 (s14), against A0's 0.369 and 0.267. The children's own nongroup plan holds many parents in coverage.

## Headline rerun (c1_rows.csv, c1_seeds.csv)
| | Fed Medicaid $B | dUN M | adult 19+ dUN M | dESI M |
|---|---:|---:|---:|---:|
| v4 s14 | 40.61 | -1.763 | +0.267 | -0.248 |
| v4 d72 | 38.17 | -1.353 | +0.369 | -0.307 |
| v5_notrim s14 | 39.91 | -1.692 | +0.216 | -0.333 |
| v5_notrim d72 (seed 506) | 37.39 | -1.243 | +0.349 | -0.390 |
| d72 seeds 507 / 508 / 509 | 36.21 / 36.24 / 36.34 | -1.249 / -1.245 / -1.256 | +0.342 / +0.336 / +0.330 | |
| d72 v5_notrim 4-draw mean (SD) | 36.55 (0.57) | -1.248 (0.006) | +0.339 (0.008) | -0.373 (0.012) |

Against the predictions:
- **d72 vs s14 (v4):**
  - Fed -$2.44B: in range (-1.5 to -3.0) ✓.
  - dUN less negative by 0.41M: **above the 0.10-0.25 range (miss)**.
  - Adult 19+ +0.10: in range ✓.
- **v5_notrim vs v4 (d72):**
  - Fed -0.78B, dUN +0.11, adult -0.02: inside the stated ± ranges.
  - In seed-SD terms, Fed v4 minus the v5_notrim mean = 2.85 SD: **the "> 2 SD" surprise line is crossed**. Caveat: v4 is a single draw; SD from 4 draws.
- **Seed SD of Fed Medicaid:** $0.57B, **below the predicted $1.5-3B** (not a surprise line; g_dual re-solve, as anticipated).

## Vintage (beta 1.05e-3, theta 0.025657, d72; c1_vintage.csv)
- Fed +$0.12B (0.2 SD) ✓.
- Adult 19+ -0.016 (inside ±0.05 ✓).
- **dUN -0.193M: predicted < 1 seed SD, observed 33 SD (miss).** The seed SD of dUN is tiny (0.006), so any deterministic change looks huge in SD units. In materiality terms (0.1M) it is material.
- dESI +0.148; net federal +$0.92B.
