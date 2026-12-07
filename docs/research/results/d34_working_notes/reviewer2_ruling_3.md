# Reviewer2 ruling 3: expiration-contrast results (PY2025 to PY2026)

2026-12-07. Reviewed the protocol (`cc155b2`, addendum `d54c592`), the script (`326ec47`), `results/aca_ptc_reconciliation/expiration_contrast/*.csv` and the uncommitted draft memo. Figures marked **[R2]** are my arithmetic on committed CSVs. They are post hoc and descriptive. I ran no code.

## Verdicts

The verdicts stand as registered: **E1 pass** (R 1.44 to 2.49; inconclusive at k = 2) and **E2 fail high** (R 6.28 to 6.40). The registered rules were applied correctly. Four states were dropped under the missing-cell rule (1.8% of selections), and the 65+ bounds were applied as registered. The memo reports both misses honestly.

## (1) Can the E1 pass support "hypothesis 2 weakened"? No.

- **Premium growth.** The protocol pre-registered a premium-growth bias that pushes R1 down and stated that "a pass is weakened."
- **A second downward bias, visible in the data [R2, post hoc].** `FPL_300_400` is the only reported band that *rose*, by 7.9% (+0.13M). Every other band from 100% to 400% fell 2% to 7%. That pattern is the signature of income re-attestation below the restored 400% cliff. If 300-400% had instead fallen like its neighbors (about 5% to 7%), roughly 0.2M of the 0.50M reported decline at or above 400% is reclassification, not exit. In that case the observed decline is about 18% (1.56M to about 1.28M) on reported bands, or less after netting `FPL_OTHR`, and R1 is about 3.5 or higher: **fail high**.
- **Conclusion.** Both biases push R1 *down*, so the observed R1 is a lower bound on the true ratio. A pass in that position cannot exclude fail high, and the k = 2 sensitivity is already inconclusive.

**Ruling: hypothesis 2 stays where it was: leading, not supported, not weakened.** One more thing needs saying. The interpretation rule that "an E1 pass attributes the stock-test excess to vintage or concept" came from my ruling 2, item 7. I did not anticipate re-attestation at the cliff, so that rule was too strong. The memo should apply the rule as registered and record it as a design miss on my part, not as a finding.

## (2) Is the below-400% post hoc reading fair? Partly; it is overstated.

- **Arithmetic.** The arithmetic is right [R2]: the model's below-400% stock falls 24.0% (17.26M to 13.11M), and observed below-400% selections, including unknown income and 65+, fall 3.0%.
- **OEP muting falls mainly below 400%.** First-year OEP muting is not spread evenly by income. Auto re-enrolled people with $0 premiums who now owe a premium are concentrated at 100-150%. A crude paid-enrollment comparison [R2]: the February effectuated decline is 2.61M. Assign the at-or-above-400% part its full OEP decline (0.50M). That leaves about 2.1M of about 22.8M below 400%, a decline of about 9%, against the model's 24%, so R is about 2.6. That is inside [1, 3], although February still mutes non-payment later in the year.
- **Two further distortions.** Re-attestation also pads the 300-400% band. And the integrity and immigrant confounders push the observed decline up, which biases R down, as the memo says.
- **Model pattern differs from the observed one [R2].** The model's decline rises with income below 400%: 10% at 100-150% and 27% to 37% at 150-400%. The observed decline is flat at 2% to 7%. Children are the starkest case: the model's 0-17 stock falls 32%, while observed selections *rose* 3.4%. These are shape facts, not level facts, and they survive any uniform muting adjustment.

**Required wording:** "Below 400%, the model's decline is about 8x the observed OEP decline, and about 2.5x on a crude paid-enrollment bound. Muting, re-attestation and confounders cannot yet be separated from over-response. The model's decline rises with income and hits children hardest, while the observed decline is flat and children rose. This is a lead consistent with the reconciliation's below-400% count excess, not yet the strongest one."

## Required memo changes

1. Replace the first "What it means" bullet with: "E1 passes as registered, but both known biases (premium growth, pre-registered; re-attestation into 300-400%, post hoc) push R1 down, so the pass cannot exclude fail high. Hypothesis 2 unchanged. The registered attribution rule was too strong (Reviewer2's design miss)."
2. In the E2 bullet, label the 2.6 ratio as post hoc and February as still muted.
3. Use the below-400% wording above, and add the band and age shape table from `model_by_fpl.csv`, `cms_by_fpl.csv`, `model_by_age.csv` and `cms_by_age.csv`.

## (3) Next test

**Primary: a state-level paid-enrollment contrast.** Compare the February 2025 to February 2026 effectuated change by state, and the change in APTC recipients by state where published, with the model's state-by-state enhanced-to-current-law change. This test has four advantages:
- it uses paid enrollment, which removes most of the OEP-muting problem;
- effectuated 2026 data were never used in fitting;
- cross-state variation in premium increases and income mix tests the *shape* of the response, not just its level;
- most enrollment is below 400%, so the test targets the larger half of D34.

Endpoints to register:
- the national R, using the same [1, 3] band;
- the slope of the observed change on the model change across states, with a pre-set acceptable range;
- a residual check against each state's share of enrollment at or above 400% in PY2025.

Before registering, check the confounders by state: state subsidy backfills (for example NM, MD, CA, NJ, CO), platform moves (GA, IL) and state-based marketplace auto re-enrollment rules. These must be fixed in advance. The comparison remains first-year, so retain the CBO 0.58 rationale.

**Then:** ACS PUMS age by income for the credit per entrant above 400% (ruling 1). Hold the PY2024-price bridge in reserve. Within-year monthly effectuated attrition in 2026 is descriptive support for the steady-state gap.

No parameter or default changes. D34 stays open.
