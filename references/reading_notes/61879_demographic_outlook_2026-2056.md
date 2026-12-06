# CBO 61879, The Demographic Outlook: 2026 to 2056 (January 2026)

File: `references/baselines/2026-01_61879_demographic_outlook_2026-2056.pdf` (39 pp). Extract in `references/text_extracts/`; figure data in `references/baselines/2026-01_61879_demographic_outlook_figure_data.xlsx`.

> **Provenance (Reader, 2026-11-28; review tier D, stub):** only the population definitions matter to us; targeted search by the Reader under the owner's low-token shortcut.

- PDF p.2: "The Social Security area population is projected to increase from 349 million people this year to 364 million in 2056."
- PDF p.2: "CBO produces two projections of that civilian noninstitutionalized population using differing data from federal agencies." That projection is for people "age 16 or older who are not on active duty with the armed forces or in institutions" (same page), used for economic projections.
- PDF p.2: net immigration reduced for 2025-2029 because of administrative actions and P.L. 119-21.
- Relevance: D4/D18b reweight to the SS-area population; D39(a) says HISIM2 uses the civilian noninstitutional under-65 population. This report's civilian noninstitutional projection is age 16+, not by under-65 age group, so it does not directly give the under-65 target; CBO's adjusted CPS weights (already used in `base_file/R/10_reweight.R` stage 1) remain the practical source. LOW-MEDIUM.
