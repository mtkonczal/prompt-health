# Brief for Wave 3 reading subagents (CBO documentation, HISIM2-grounded microsimulation project)

You are helping the Reader (Claude Opus 5.5) read CBO documents for a project that rebuilds CBO's health insurance microsimulation HISIM2 in R. The owner is a policy economist; following CBO's documentation is the point of the project. Your job is to read assigned PDFs IN FULL and write one draft reading note per document. The Reader will machine-check every quote and number you write against the PDF text, then review and publish your notes. Accuracy matters far more than length.

## Hard rules
- READ-ONLY everywhere except your drafts directory (given in your task). Do not edit code, plans, or anything in the repo. No R runs. No git commands that modify anything. Never run R inside references/code_releases/github/*.
- Never quote a number or sentence you did not read on the page. If unsure, write UNVERIFIED. Distinguish CBO statements from your inferences ("my inference", "derived").
- Avoid em dashes in your prose (quotes keep CBO's punctuation).

## Sources
- PDFs: /Users/mtkonczal/Documents/command_line_AI_projects/cracking_HISIM2/references/<path>
- Text extracts (use these; one page per form feed \f; first line is a header to skip):
  - layout: /Users/mtkonczal/Documents/command_line_AI_projects/cracking_HISIM2_wt/cbo-reading/references/text_extracts/<base>.txt
  - raw reading order (better for two-column pages): /private/tmp/claude-501/-Users-mtkonczal-Documents-command-line-AI-projects-cracking-HISIM2-wt-cbo-reading/907065aa-062a-4727-95e9-2ce859c63bdd/scratchpad/raw/<base>.txt
  - To print with PDF page numbers: awk 'BEGIN{p=1} /\f/{n=gsub(/\f/,"\f"); p+=n} {print "[p"p"] "$0}' FILE   (for the layout file, skip line 1 first: tail -n +2 FILE | awk ...)
  - Use the Read tool on the PDF (pages option) for figures/tables that the text extract garbles.
- Project context (read before writing section (e); read-only; use the Reader's worktree, which has the latest main merged), at /Users/mtkonczal/Documents/command_line_AI_projects/cracking_HISIM2_wt/cbo-reading/ (the main checkout /Users/mtkonczal/Documents/command_line_AI_projects/cracking_HISIM2/ holds the PDFs and data/):
  - PROGRESS_PLAN.md: section 0 (lines ~9-30) and section 6 decisions D1-D42 (search for '- **D'; D39-D42 are new: D39 base-file items, D40 60437 fit target was a diluted average (no refit now), D41 Wave 2 items, D42 Phase 3 switch design in choice_model/output/p3_switch_design.md). Cite decisions by id (D17, D35, ...).
  - NewPath.md (plan of record: Phases 1-5, policy modules A-E).
  - choice_model/output/p3_comparators.md (Phase 3 Medicaid-loss comparators), references/score_matching_inventory.md.
  - hisim2_spec/README.md, 01_household_choice.md, 02_employer_offers.md (our reconstruction of HISIM2).
  - Code in choice_model/R/ and base_file/R/ (read as needed; cite file:line only for lines you actually read).
  - Findings so far: /Users/mtkonczal/Documents/command_line_AI_projects/cracking_HISIM2_wt/cbo-reading/references/reading_notes/SYNTHESIS.md. Format exemplar: .../reading_notes/55087_HISIM2_data_sources_WP2019.md (but use the STRICT formats below for (a) and (b), which differ from the exemplar).

## Note format (markdown; filename given in your task)
Title line, then a header paragraph: file path, page count, page convention (state the offset between printed page and PDF page), what you read, vintage/baseline.

### ## (a) Verbatim quotes (methodological)
STRICT: one bullet per quote, beginning with the PDF page, like:
`- PDF p.12 (printed p.8): "exact words copied from the page"`
Copy exactly (you may cut with ... between fragments; do not paraphrase inside quotes; do not join text across a column break or page break unless you mark it with ...). Quote everything methodological: how CBO models the thing, conventions (coverage counting, income concepts, timing, baselines), behavioral assumptions, elasticities, data sources, what is held fixed.

### ## (b) Numbers
STRICT markdown table with exactly these 6 columns:
`| Value | Units | Year/vintage | Printed page | PDF page | Stated/derived |`
- Value: the number(s) exactly as printed (e.g. "3.4 million", "$415 billion", "7.6%"). One concept per row; several numbers per row only if they are all on the same PDF page.
- PDF page: the single PDF page number where every number in the row is printed.
- Stated/derived: "stated" if printed; "derived (formula)" if you computed it (derived rows are not machine-checked, so show the arithmetic).
Include every number that matters for us: coverage effects by source, uninsured shares, take-up rates, elasticities, premiums, costs, FPL bands, dates.

### ## (c) Methodology relevant to us
How CBO models the thing; conventions; behavioral assumptions; elasticities; data sources; what is held fixed. Mark inferences.

### ## (d) NOT STATED
Open questions this document does not answer.

### ## (e) Conflicts or confirmations versus our plan and code
Each item: what CBO says (with PDF page), what we do (decision id and/or file:line you read), and an impact tag HIGH / MEDIUM / LOW. HIGH = would change a recorded decision or require a rerun. Say plainly if something means a rerun or redesign. Be concrete; skip generic confirmations.

## Return (your final message, short)
1. Paths of the draft notes written.
2. For each document, up to 5 findings tagged HIGH/MEDIUM with PDF page, especially anything that contradicts a recorded decision or bears on Phase 3 (Medicaid-loss test: uninsured share of people losing Medicaid, marketplace/employer take-up, work-requirement treatment, income bands) or Phase 4 (employer offers, ESI contributions, wage pass-through, federal ledger).
3. Anything you could not read (image-only pages etc.).
