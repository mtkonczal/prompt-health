# Model for a short CBO-style report

A guide to aim for, distilled from CBO's cost estimates and letters on premium tax credits and health coverage (S. 3385, H.R. 1834, 60437, 61734, 61506, 58313, 61377, the December 2024 "not extending" letter). Written so it can be fed to an agent as the target form. Describes what the reports share, not what any one policy needs.

## Two formats

- **Cost estimate:** 2 pages, about 600 words. Title block, one table, three or four short paragraphs.
- **Letter to a requester:** 3 to 8 pages, 1,500 to 2,500 words of prose, 2 to 4 tables. Organized around the questions the requester asked.

## Principles

1. **The request frames the report.** State who asked and what they asked, often as a short bulleted list. Every section answers one of those questions. Nothing is included because the model can produce it.
2. **The answer comes first.** The opening paragraph gives the headline budget number and the headline coverage number, with the window and the counterfactual. A reader who stops there has the result.
3. **Every estimate is relative to something named.** "Relative to current law", "relative to the January 2025 baseline". Say it once near the top, then state numbers without repeating it.
4. **Assumptions are dated and up front.** Baseline vintage, assumed enactment date, fiscal vs calendar year, any convention that changes the number (partial credit for unfinalized rules, debt service excluded).
5. **The structure is fixed.** Same order every time, so two reports can be compared by eye.
6. **Tables carry the evidence; prose guides the reader to them.** Few tables, one job each. The text never restates a table cell by cell.
7. **Numbers are rounded and stated once.** "3.4 million", "$335 billion", "7.6 percent lower". No false precision, no confidence bands in the body. Uncertainty is described by mechanism in a sentence.
8. **Mechanisms, not methods.** One sentence says why a number moves (employers drop offers and raise wages; healthier people enroll and premiums fall; 2026 premiums were already set). The model itself is cited in a footnote, never explained in the text.
9. **Plain, institutional prose.** Third person, short declarative sentences, no adjectives of emphasis, no argument for the method, no first person. The report responds; it does not advocate.
10. **Stop when the questions are answered.** No summary, no discussion of caveats beyond those that change the reading of a number, no comparison to other estimators.

## Skeleton

1. **Title block.** Re: line stating the policy and the question. Date. Window.
2. **Opening.** Who asked, what policy, relative to what. Headline deficit effect for the window. Headline change in the number of insured.
3. **Policy description.** How the policy changes the rule, in two to four sentences. Where the current rule matters, a small table of current law vs the policy.
4. **Budget effects.**
   - One number for the window, then the decomposition into its parts (credit cost, outlays vs revenue, offsets, other programs).
   - A sentence on each offset, with its mechanism.
   - Memorandum: debt service, shown separately and labeled as outside the estimate.
5. **Coverage effects.** Total change in the insured, then the split into marketplace, Medicaid and CHIP, nongroup outside the marketplace, and employer coverage, as a bulleted list. One sentence on what drives the largest component.
6. **Premium effects.** Change in the benchmark premium, by year or on average, and the one-sentence reason.
7. **Requester-specific items.** One short subsection per extra question (income distribution of new enrollees, share in fully subsidized plans, a particular population). Each gets its own number and, if needed, its own small table.
8. **Timing notes.** Anything that makes early years differ from later ones (premiums already set, people staying enrolled temporarily, effects that persist after a policy ends).
9. **Close.** "I hope this information is helpful." Signature. Staff contacts on cost estimates.

## Standard tables

- **Budget table.** Columns: each fiscal year, then 5-year and 10-year totals (shaded). Rows: estimated budget authority, estimated outlays, revenues (on-budget, off-budget), net effect on the deficit (on-budget, off-budget), memorandum for debt service. Millions of dollars. Sources line and footnotes under the table.
- **Coverage.** Usually a bulleted list in the text; a year-by-type table when the policy phases in.
- **Composition table.** Only when asked: enrollees or credits by income band, with average credit per enrollee.
- **Current law vs policy table.** Only when the rule change itself is the point (maximum contribution by income).

Table titles say what is estimated and for which policy. Units are in the header. Rows and columns are the same from report to report.

## Footnote conventions

- Cite the methods document, not the model internals.
- Define terms once, at first use (benchmark premium, direct spending).
- Give the baseline publication and date.
- Explain any rounding or convention that makes two numbers look inconsistent.
- Years: say whether they are fiscal or calendar.

## Voice checklist

- Opens with the answer, not with background.
- Every paragraph either states a number or explains why a number moves.
- Each number appears once in the prose, with its window and its comparison.
- No sentence argues that the method is good.
- No first person; no rhetorical questions; no "importantly" or "notably".
- Roughly one table per 400 words in a letter, one per document in a cost estimate.

## What is deliberately missing

Fit statistics, sensitivity grids, parameter values, model validation, history of past misses, discussion of other estimators' numbers, charts (rare; two bar figures in the distributional letter), and any recommendation.

## Use as a prompt

> Write a [cost estimate | letter] following `reportideas.md`. Requester question: [...]. Policy: [...]. Counterfactual and baseline: [...]. Fill the standard tables from [results files]. Lead with the headline budget and coverage numbers. Use only mechanism sentences from [mechanism notes]. Stop when each question is answered.
