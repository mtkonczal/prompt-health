# CBO 61506, Clarifications of Marketplace Coverage and Eligibility Under P.L. 119-21 and the 2025 Marketplace Integrity and Affordability Rule (letter to Arrington, Guthrie, Smith; August 25, 2025)

File: `references/cost_estimates/2025-08_61506_PL119-21_marketplace_clarifications.pdf` (10 pp; printed = PDF page). Extract in `references/text_extracts/`.

> **Provenance (Reader, 2026-11-28; review tier C):** targeted search of the full text by the Reader under the owner's low-token shortcut (coverage effects, PTC eligibility, unsubsidized purchase, improper enrollment). Already partly checked for D32 in `choice_model/output/p3_comparators.md`.

## (a) Verbatim quotes
- PDF p.2: "CBO estimates that those provisions will increase the number of people without health insurance, in total, by 2.1 million in 2034."
- PDF p.4: "People who lose eligibility for the advance premium tax credit under the act can still enroll in a marketplace plan without the advance premium tax credit; some who lose eligibility will become uninsured."
- PDF p.5: "However, about 400,000 (or 22 percent) of the 1.8 million people will have access to employment-based coverage that, although subsidized, is considered unaffordable for the purpose of determining eligibility for the premium tax credit."
- PDF p.5: "CBO estimates that the act will reduce gross benchmark premiums by 0.6 percent in 2034."
- PDF p.6: "Such overstatements occur predominantly in states that have not expanded Medicaid."
- PDF p.7: "The agency has, however, specifically estimated that 1.3 million marketplace enrollees improperly claimed the premium tax credit via intentional overstatement of income for 2023; 2.3 million enrollees did so for 2025."
- PDF p.7: "Enrollment data from HealthCare.gov analyzed by CBO showed that 1.7 million people reported income between 100 percent and 105 percent of the FPL in states that had not expanded Medicaid in 2023."
- PDF p.7: "CBO estimates that the number of marketplace plan selections for people who reported income between 100 percent and 138 percent of the FPL increased from 4.3 million to 7.1 million between the 2023 and 2025 open enrollment periods."

## (b) Numbers
| Value | Units | Year/vintage | Printed page | PDF page | Stated/derived |
|---|---|---|---|---|---|
| 2.1 million | uninsured increase, provisions covered (separate effects sum to 2.4 million) | 2034 | 2 | 2 | stated |
| 400,000; 22 percent; 1.8 million | losers of advance PTC with unaffordable ESI access | 2034 | 5 | 5 | stated |
| 0.6 percent | benchmark premium reduction | 2034 | 5 | 5 | stated |
| 1.3 million; 2.3 million | improper PTC via income overstatement | 2023; 2025 | 7 | 7 | stated |
| 1.7 million | enrollees reporting 100-105% FPL, non-expansion states | 2023 | 7 | 7 | stated |
| 4.3 million; 7.1 million | plan selections at 100-138% FPL | 2023; 2025 OEP | 7 | 7 | stated |

## (c) Methodology
PTC losers under the listed provisions can buy unsubsidized; improper enrollment is modeled explicitly and expected to abate after ePTC expiry and with 2028 verification.

## (d) NOT STATED
Anything about sec. 71119 (work requirements) or unsubsidized purchase for people barred under it (confirmed again by search).

## (e) Conflicts / confirmations
1. Confirms the D32 amendment: 61506 does not address sec. 71119; its "can still enroll ... without the advance premium tax credit" (PDF p.4) is about the provisions it lists. LOW (confirmation).
2. Bears on D9(b) and NewPath Phase 4 task 3 (the 100-150% FPL improper-enrollment bulge in `base_file/R/11_marketplace_adjust.R`): CBO itself estimates 2.3M improper income overstaters in 2025 and a 4.3M to 7.1M jump in 100-138% FPL selections, concentrated in non-expansion states. Supports trimming the CMS-mapped bulge in a v5 base file rather than taking it at face value. MEDIUM.
