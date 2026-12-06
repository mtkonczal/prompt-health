# HISIM2 code release (May 2020): HISIM2_variable_descriptions.pdf (36 pp) and HISIM2_macro_variable_descriptions.pdf (2 pp)

Files: `references/code_releases/extracted/2020-05/docs/`. Extracts in `references/text_extracts/`.

> **Provenance (Reader, 2026-11-28; review tier D, stub):** reference lists, not prose; skimmed by the Reader under the owner's low-token shortcut. Search the committed extracts when a variable is needed.

- Variable descriptions: per-SAS-file lists of variables (e.g. `keep_vars_decision_maker.sas`: `disp_inc` "Disposable income for the HIU", `magipov_&dim.` "MAGI as a share of FPL of HIU member &dim.", `undoc_&dim.`, `hiu_member_type_&dim.`, `mtr_fic_er_&dim.`, `tx_exch_unit_id_&dim.`). The FPL variable is MAGI as a share of FPL at the member/exchange-unit level, consistent with D31's annual MAGI bands.
- Macro variables: run-control and policy parameters for the employer WTP/tax-benefit routine (`calc_employer_wtp_taxbenefit.sas`): employer mandate size, amount and disregard, premium factors by tier on/off marketplace, `&dim_HC` "Maximum number of nondependent children in an HIU held constant", excise-tax thresholds.
- No parameter values. Already used to build `hisim2_spec/02_employer_variables.csv`. LOW.
