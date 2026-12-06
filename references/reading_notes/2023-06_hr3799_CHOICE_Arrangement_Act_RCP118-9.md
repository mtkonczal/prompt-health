# CBO cost estimate: Rules Committee Print 118-9 (H.R. 3799, CHOICE Arrangement Act), as amended by Amendment 8 (Smith), June 20, 2023

> **Provenance (Reader, 2026-11-28; review tier B):** drafted by a Wave 3 reading subagent from the full document; published by the Reader under the owner's low-token shortcut. Every verbatim quote in (a) and every 'stated' number in (b) was machine-checked against the PDF text extracts by PDF page (`references/reading_notes/tools/verify_note.py`); all failures were fixed against the page or checked by hand on the page image (corrections marked [Reader]). Section (e): items tagged HIGH were checked by the Reader against the PDF and code; MEDIUM and LOW items were NOT individually checked and should be treated as the subagent's reading.

File: `references/cost_estimates/2023-06_hr3799_CHOICE_Arrangement_Act_RCP118-9.pdf`, 2 pages. Page convention: printed page = PDF page (p. 2 carries "Page 2"). Read in full (layout extract). Vintage: not stated in the document (my inference: CBO's May 2023 baseline period, UNVERIFIED); window FY2023-2033. Titles: I Association Health Plans (AHPs); II CHOICE Arrangement Act (ICHRA codification); III Self-Insurance Protection Act (stop-loss); IV Small Business Flexibility Act; V rescission from the Prevention and Public Health Fund. ICHRA is out of scope per D33.

## (a) Verbatim quotes (methodological)

- PDF p.2 (printed p.2): "CBO and the staff of the Joint Committee on Taxation (JCT) estimate that title I would increase federal deficits by $579 million over the 2023-2033 period, primarily because more self-employed people would take up health insurance coverage through association health plans."
- PDF p.2 (printed p.2): "That increase would be slightly offset by effects stemming from lower premiums by the movement of people who currently have insurance from the fully regulated nongroup and small-group market into association health plans."
- PDF p.2 (printed p.2): "CBO and JCT estimate that after 2028, when the policy would be fully in effect, title I would increase the number of people with health insurance purchased through association plans by about 200,000 per year, on average."
- PDF p.2 (printed p.2): "The agencies estimate that under current law, about 40,000 (or 20 percent) of that group have no insurance, and the rest have insurance purchased in the fully regulated nongroup or small-group markets."
- PDF p.2 (printed p.2): "The agencies’ analysis of state laws indicates that few states prohibit the sale of stop-loss coverage; thus, the bill’s preemption of state laws would affect only a small number of people."
- PDF p.2 (printed p.2): "CBO expects that the outlay savings would be less than the reduction in funding because under current law some of that funding would not be spent."
- PDF p.2 (printed p.2): "CBO and JCT estimate that title II, the CHOICE Arrangement Act, and title IV, the Small Business Flexibility Act, would not affect direct spending or revenues."

## (b) Numbers

| Value | Units | Year/vintage | Printed page | PDF page | Stated/derived |
|---|---|---|---|---|---|
| 0; 0; -2; 9; 20; 28; 32; 33; 34; 37; 40; 55; 231 | $ millions outlays, title I (AHPs), FY2023-2033, 2023-2028, 2023-2033 | FY | 1 | 1 | stated |
| 0; 0; -6; -10; -25; -43; -48; -51; -54; -55; -56; -84; -348 | $ millions revenues, title I, FY2023-2033, subtotals | FY | 1 | 1 | stated |
| -245; -231 | $ millions, title V rescission: BA 2024; outlays 2023-2033 | FY | 1 | 1 | stated |
| 0; -50; -66; -63; 16; 71; 80; 84; 88; 92; 96; -92; 348 | $ millions total deficit, FY2023-2033, subtotals | FY | 1 | 1 | stated |
| $579 million | title I deficit increase | 2023-2033 | 2 | 2 | stated |
| about 200,000 | additional AHP enrollees per year, on average, after 2028 | after 2028 | 2 | 2 | stated |
| about 40,000 (or 20 percent) | of those AHP enrollees uninsured under current law | after 2028 | 2 | 2 | stated |
| $245 million; $231 million | Prevention and Public Health Fund cut (2024); outlay decline | 2023-2033 | 2 | 2 | stated |
| $99 million | UMRA intergovernmental threshold, 2023 | 2023 | 2 | 2 | stated |
| $579 million | title I deficit check | 2023-2033 | 1 | 1 | derived (231 outlays + 348 revenue loss) |
| about 160,000 | AHP enrollees moving from fully regulated nongroup or small-group coverage | after 2028 | 2 | 2 | derived (200,000 - 40,000) |

## (c) Methodology relevant to us

- **ICHRA (title II): zero.** CBO and JCT score no direct spending or revenue effect (p. 2). No reason is given. My inference: the bill codifies the 2019 ICHRA regulation already in current law and baseline (the companion Ways and Means estimate says it "would codify a regulation", WaysMeans June 7 p. 5), so codification changes nothing relative to the baseline. CBO publishes no ICHRA take-up or coverage number here.
- **AHPs (title I).** Phased in, "fully in effect" after 2028 (p. 2); outlays and revenue losses ramp from FY2025 to about FY2029 (p. 1). Coverage: +200,000 AHP enrollees a year after 2028, 20% previously uninsured, 80% movers from regulated nongroup or small-group markets. CBO says the deficit increase is "slightly offset by effects stemming from lower premiums" from that movement (p. 2), but does not say which premiums fall (AHP premiums, or regulated-market premiums and hence PTCs). I do not infer a selection direction.
- **Averaging.** The 200,000 is stated for years after full implementation ("after 2028"), not a 10-year average; no zero-year dilution.

## (d) NOT STATED

- Why ICHRA codification scores zero; any baseline ICHRA take-up or coverage effect.
- Baseline vintage.
- Split of AHP movers between nongroup and small-group; their income/subsidy status; effect on marketplace premiums or PTC outlays separately.
- Any-source vs primary-source counting.

## (e) Conflicts or confirmations versus our plan and code

1. **ICHRA out of scope (D33) confirmed by CBO's own zero.** CBO gives no ICHRA coverage number to match (p. 2), so D33's "cite outside estimates" stands; nothing to add to Phase 4. LOW.
2. **AHP segment.** The +200,000 AHP effect (p. 2) would need a market segment we do not model; consistent with `score_matching_inventory.md:159` (X). Inventory row figures (+200k, 40k, +$348M, AHP +$579M, ICHRA $0) all match pp. 1-2. LOW.
3. **No Medicaid content; no Phase 3 bearing.** LOW.
