# CBO documentation reading plan (approved by owner 2026-11-28, D38)

PDFs live in the MAIN checkout (gitignored, not in this worktree): /Users/mtkonczal/Documents/command_line_AI_projects/cracking_HISIM2/references/...
Write notes here: references/reading_notes/<publication-or-short-name>.md, plus SYNTHESIS.md.

## Wave 1 (first; feeds the Phase 3 pre-registration)
- references/external/other_models/cbo_not_in_cost_estimates/2025-06-04_cbo_wyden_pallone_neal_letter_MIRROR_hickenlooper_senate.pdf
- references/baselines/2026-07_62539_federal_subsidies_2026-2036.pdf
- references/model_docs/2018-02_53571_how_cbo_jct_analyze_coverage_proposals.pdf
- references/model_docs/2018-05_how_cbo_defines_coverage_under65.pdf

## Wave 2 (before Phase 4)
- references/external/other_models/cbo_not_in_cost_estimates/2024-12-05_cbo_not_extending_ePTC_uninsured_premiums_letter_MIRROR_shaheen_senate.pdf
- references/model_docs/55087_HISIM2_data_sources_WP2019.pdf
- references/model_docs/55498_AEI_presentation_2019-07.pdf
- references/model_docs/57431_synthetic_firms_WP2021-15.pdf
- references/cost_estimates/56620_near_universal_coverage_options_2020.pdf

## Wave 3 (everything else that is not a single-payer paper; owner request)
- references/baselines/2016_51385_federal_subsidies_2016-2026.pdf
- references/baselines/2017-09_53091_federal_subsidies_2017-2027.pdf
- references/baselines/2018-05_53826_federal_subsidies_2018-2028.pdf
- references/baselines/2019_55085_federal_subsidies_2019-2029_visual_summary.pdf
- references/baselines/2019_55085_federal_subsidies_2019-2029.pdf
- references/baselines/2020_56571_federal_subsidies_2020-2030.pdf
- references/baselines/2022_57962_federal_subsidies_2022-2032.pdf
- references/baselines/2023-09_59273_federal_subsidies_2023-2033.pdf
- references/baselines/2026-01_61879_demographic_outlook_2026-2056.pdf
- references/baselines/2026-02_51298_baseline_health_insurance_coverage_and_subsidies.pdf
- references/baselines/2026-02_62052_economic_outlook_17_slides.pdf
- references/baselines/2026-02_62380_baseline_subsidies_presentation.pdf
- references/code_releases/extracted/2020-05/docs/HISIM2_macro_variable_descriptions.pdf
- references/code_releases/extracted/2020-05/docs/HISIM2_variable_descriptions.pdf
- references/code_releases/extracted/2020-05/docs/Overview_of_HISIM2_code.pdf
- references/cost_estimates/2022-07_58313_health_insurance_policies_Crapo_letter.pdf
- references/cost_estimates/2023-04_59102_limit_save_grow_act_letter.pdf
- references/cost_estimates/2023-04_59109_medicaid_work_requirements_HR2811.pdf
- references/cost_estimates/2023-05_59102_limit_save_grow_sec201_savings_table.pdf
- references/cost_estimates/2023-06_hr3799_CHOICE_Arrangement_Act_RCP118-9.pdf
- references/cost_estimates/2023-06_WaysMeans_June7_markup_cost_estimate.pdf
- references/cost_estimates/2024-06_60437_permanent_ePTC_extension_letter.pdf
- references/cost_estimates/2025-05_61377_medicaid_options_state_responses.pdf
- references/cost_estimates/2025-08_61367_PL119-21_distributional_effects.pdf
- references/cost_estimates/2025-08_61367_PL119-21_SNAP_supplement.pdf
- references/cost_estimates/2025-08_61506_PL119-21_marketplace_clarifications.pdf
- references/cost_estimates/2025-09_61734_selected_health_coverage_policies.pdf
- references/cost_estimates/2025-10_61837_PL119-21_Medicaid_supplemental_estimate.pdf
- references/cost_estimates/2025-12_s3385_ePTC_extension_through_2028.pdf
- references/cost_estimates/2026-01_hr1834_ePTC_extension_through_2028.pdf
- references/model_docs/2007-10_19224_HISIM_original_technical_description.pdf
- references/model_docs/55094_coverage_under65_definitions_2015-2018_2019-04.pdf
- references/model_docs/55097_HISIM2_slide_deck_2019-04.pdf
- references/model_docs/56303_firms_behavior_deck_2020-04.pdf
- references/model_docs/57205_HISIM2_deck_2021-07.pdf
- references/model_docs/57657_synthetic_firms_IMA_presentation_2021-12.pdf
- references/single_payer_public_option/57020_public_option_nongroup_design_2021-04.pdf

Excluded by owner: single-payer papers 56811, 57637, 55150.
- references/model_docs/2021-03_57022_legal_status_foreign_born_WP2021-02.pdf   (added by lead 2026-11-28)

## Wave 3 status (paused 2026-11-28 at owner's request)

- **Done:** none.
- **In progress:** none. Nine reading subagents had been launched (groups: HISIM 2007 + 55094; HISIM2 decks 55097 + 57205; firms decks 56303 + 57657 + three 2020 code-release docs; 57020 + 57022 legal status; cost estimates in three groups; baselines in two groups). All were stopped before writing any draft; no partial drafts were kept, so every Wave 3 document restarts from page 1.
- **Not started (all 38):** every Wave 3 document listed above in this plan, plus `references/model_docs/2021-03_57022_legal_status_foreign_born_WP2021-02.pdf` (added by the lead; compare with `references/code_releases/github/legal-status-model/` and `base_file/R/07_legal_status.R`).
- **Ready for resumption:** text extracts for all 38 are committed in `references/text_extracts/` (header line: source path, SHA256, command). The subagent brief and the quote/number checker are in `references/reading_notes/tools/` (`BRIEF.md`, `verify_note.py`; the checker reads a note's (a) quotes `- PDF p.N ...: "..."` and its 6-column (b) table and checks them against the raw (`pdftotext`, no -layout) and layout extracts by PDF page). Raw extracts are not committed; regenerate with `pdftotext <pdf> <out>.txt`. Planned order: model_docs and code_releases first, then cost_estimates, then baselines.

### Wave 3 resumed 2026-11-28 (after merging main 7e8a54a; D39-D42 in context)
Nine subagents relaunched with the same groups; drafts land in the Reader's scratchpad and are published here only after the Reader's verification (references/reading_notes/tools/verify_note.py) and review. Status per document is updated below as each note is committed.
- Done (verified, published): 55097 HISIM2 deck 2019; 57205 HISIM2 deck 2021.
- **Paused again 2026-11-28 at the owner's request.** All subagents stopped. Unverified drafts (complete or partial) saved in `references/reading_notes/drafts_unverified/` for: 19224 HISIM 2007; 56303 firms deck; 57657 synthetic firms IMA; Overview of HISIM2 code; 57022 legal status; 58313; 59102 letter; 59109; 59102 sec201 table; hr3799; Ways and Means June 7; 60437; 61377; 61367 distributional; 61734; 61837; S.3385; 51385 (2016); 53091 (2017); 53826 (2018); 56571 (2020); 57962 (2022); 59273 (2023); 51298 (2026); 62380 (May 2026 presentation). All 24 have all five sections. Verifier pass after the pause: 945 quotes, 4 not found; 638 stated-number rows, 13 with a mismatch (concentrated in 57657 (7) and 62380 (4)); all still need the Reader's review of section (e).
- Not started or no draft saved: 55094; HISIM2 variable descriptions; HISIM2 macro variable descriptions; 57020 public option; 61367 SNAP supplement; 61506; H.R. 1834; 55085 visual summary and report (2019); 61879 demographic outlook; 62052 economic outlook slides; 62380 baseline presentation.
- Resume by verifying the saved drafts first (see drafts_unverified/README.md), then relaunch only for missing documents. **(Superseded the same day, see below.)**

### Wave 3 completed under the owner's low-token shortcut (2026-11-28)
All 38 documents now have a note in `references/reading_notes/`, at four review tiers (A full; B machine-verified subagent draft with HIGH items checked; C Reader targeted search; D stub). The tier list and the verified headline findings are in SYNTHESIS.md ('Wave 3 review tiers', 'Wave 3 headline findings'). The `drafts_unverified/` folder no longer exists (all drafts published as tier B). **To revisit later:** raise tier B notes to A by checking their (e) MEDIUM items; read tier C/D documents in full if they become relevant (57020 for Module D; 61879 for D39(a); variable lists for spec work). Any future subagent should get a one-page context digest rather than the full plan files (token cost).
