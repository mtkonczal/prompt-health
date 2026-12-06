# Phase 4 T2b data check: employer and worker ESI premium by firm size and tier

Analysis only. No file under `choice_model/R` was changed and no scenario was run. Only table arithmetic was done (R, one-liners).

Citation convention. The KFF report is `references/external/kff_ehbs_2025/Employer-Health-Benefits-Survey-2025-Annual-Survey.pdf` (226 PDF pages). KFF labels its tables **Figures**, not Exhibits. "KFF p." is the printed page ("KFF / Page N"); **PDF page = KFF page + 2**. Every figure number below was read off the rendered page images (the charts are embedded images, so `pdftotext` does not return them); the bar labels are legible at 150 dpi.

**Access note for the lead.** The two PDFs are gitignored (`.gitignore:19`, `references/**/*.pdf`), so they exist only in the main checkout (`../cracking_HISIM2/references/external/kff_ehbs_2025/`), not in this worktree. This worktree has only `download_info.txt`. Anyone checking a citation must open the main-checkout copy.

## 1. What local source exists

**KFF EHBS 2025** is the only local source of employer-paid versus worker-paid premium.

| Quantity | Figure | KFF p. / PDF p. | Size classes |
|---|---|---|---|
| Total premium, single and family, by firm size | 1.2 | 36 / 38 | 10-24, 25-199, 200-999, 1,000-4,999, 5,000+, All |
| Employer / worker / total premium, single and family, by firm size | 6.7 | 89 / 91 | Small (10-199), Large (200+), All |
| Same, by plan type (HMO, PPO, POS, HDHP/SO) and, for single, by size | 6.6 (type), 6.8 (type x size, single only) | 88 / 90 and 89 / 91 | Small, Large |
| Employer / worker / total, all firms, 1999-2025 | 6.4 (single), 6.5 (family) | 87 / 89 and 88 / 90 | All firms |
| Worker share of premium (average percent) | 6.1 (time), 6.2 (size) | 86 / 88 | Small, Large, All |
| Distribution of worker share in four bins (0, 0-25, 25-50, >50 percent) | 6.10 | 91 / 93 | Small, Large, All |
| Distribution of worker dollar contribution in bins | 6.13 (single), 6.14 (family) | 93 / 95 | Small, Large, All |

**MEPS-IC.** There is no MEPS-IC table anywhere in the repo. `data/raw/meps/` holds MEPS-HC household files only (h181, h243, h251, h256; see each `download_info.txt`). MEPS-IC appears only in prose in `references/text_extracts/` (CBO documents describing its use) and `references/MANIFEST.md`; none of those is a data table. Design doc `p4_design.md` section 3 already says this.

**Distributions.** Percentiles do not exist. KFF gives means, plus binned histograms by Small/Large/All (Figures 6.13, 6.14, 6.10). Binned shares for worker dollar contribution, as read from the bar labels (percent of covered workers):

| Bin, single (Fig. 6.13) | Small | Large | All |
|---|---|---|---|
| $0 | 29 | 7 | 12 |
| $1-$499 | 5 | 6 | 6 |
| $500-$999 | 11 | 16 | 15 |
| $1,000-$1,499 | 11 | 26 | 22 |
| $1,500-$1,999 | 15 | 22 | 20 |
| $2,000-$2,499 | 13 | 13 | 13 |
| $2,500-$2,999 | 6 | 5 | 6 |
| $3,000+ | 9 | 5 | 6 |

| Bin, family (Fig. 6.14) | Small | Large | All |
|---|---|---|---|
| $0 | 9 | 1 | 3 |
| $1-$1,499 | 3 | 2 | 2 |
| $1,500-$2,999 | 5 | 7 | 7 |
| $3,000-$4,499 | 8 | 22 | 18 |
| $4,500-$5,999 | 14 | 24 | 22 |
| $6,000-$7,499 | 12 | 21 | 19 |
| $7,500-$8,999 | 12 | 12 | 12 |
| $9,000-$10,499 | 6 | 3 | 3 |
| $10,500-$11,999 | 5 | 3 | 3 |
| $12,000+ | 28 | 6 | 11 |

Caveats on these bins: they are read from chart labels, so each is rounded to whole percent and the columns need not sum to 100. The text on KFF p. 91 (PDF 93) gives matching cross-checks (small firms: 34% under $500 single, 29% at $2,000+; family 12% under $1,500, 33% at $10,500+; large firms: 13%, 23%, 3%, 9%). Those are consistent with the bins: for example small-firm single under $500 is 29 + 5 = 34, and small-firm family $10,500+ is 5 + 28 = 33. The KFF text for large firms says "firms with 200 or more workers"; the chart legend says "Large Firms".

So a distribution by two size classes (small, large) is available as bins. A distribution by the model's three size classes is not.

## 2. Proposed table: firm size class x tier

Model size classes (`11_employer_offers.R:158`, `eo_size()`): `lt100` = NOEMP 1-3 (under 10, 10-49, 50-99); `100_999` = NOEMP 4-5; `1000p` = NOEMP 6.

KFF 2025 covers firms with 10+ workers only: the survey dropped 3-9 worker firms in 2025 (KFF p. 32, PDF 34, "Exclusion of Firms with Fewer than 10 Employees"). KFF reports the 2024 effect of including them as a $13 change in the average family premium, because they hold 3.7% of covered workers.

KFF's size cut points are 10-24, 25-199, 200-999, 1,000-4,999, 5,000+ (Fig. 1.2, premium total only) and Small 10-199 / Large 200+ (Section 6, the only place employer and worker splits appear). No KFF cut at 100.

**Table A. What KFF publishes, 2025 dollars, covered-worker weighted means.**

| KFF class | Single total | Single worker | Single employer | Family total | Family worker | Family employer | Source |
|---|---|---|---|---|---|---|---|
| Small, 10-199 | $9,211 | $1,354 | $7,857 | $26,054 | $8,889 | $17,165 | Fig. 6.7, KFF p. 89 / PDF 91 |
| Large, 200+ | $9,361 | $1,468 | $7,893 | $27,280 | $6,227 | $21,053 | Fig. 6.7 |
| All | $9,325 | $1,440 | $7,884 | $26,993 | $6,850 | $20,143 | Fig. 6.7; also 6.4 and 6.5 |
| 10-24 (total only) | $8,785 | n/a | n/a | $24,755 | n/a | n/a | Fig. 1.2, KFF p. 36 / PDF 38 |
| 25-199 (total only) | $9,335 | n/a | n/a | $26,414 | n/a | n/a | Fig. 1.2 |
| 200-999 (total only) | $9,506 | n/a | n/a | $26,655 | n/a | n/a | Fig. 1.2 |
| 1,000-4,999 (total only) | $9,663 | n/a | n/a | $27,744 | n/a | n/a | Fig. 1.2 |
| 5,000+ (total only) | $9,207 | n/a | n/a | $27,326 | n/a | n/a | Fig. 1.2 |

Worker share of premium (average of firm-level percentages, which KFF says "may not necessarily equal the average worker contribution divided by the average premium", KFF p. 85 note, PDF 87): single 16% for Small, Large, All; family 36% Small, 23% Large, 26% All (Fig. 6.2, KFF p. 86 / PDF 88).

**Table B. Mapping to the model's classes (a proposal, with every misalignment flagged).**

| Model class | KFF source used | Single worker / employer / total | Family worker / employer / total | Alignment |
|---|---|---|---|---|
| `lt100` (NOEMP 1-3) | Small 10-199, Fig. 6.7 | $1,354 / $7,857 / $9,211 | $8,889 / $17,165 / $26,054 | **MISALIGNED.** KFF Small runs to 199, the model stops at 99, so 100-199 firms are in KFF's cell and in the model's `100_999`. KFF has no firms under 10; the model's NOEMP 1 (<10) has no KFF counterpart. Proposal: use the Small row for all of `lt100` and flag it. |
| `100_999` (NOEMP 4-5) | No clean cell. Candidates: Large 200+ (Fig. 6.7) as a floor of 200, or Small. | none clean | none clean | **MISALIGNED.** This class straddles KFF's Small/Large boundary (100-199 is Small, 200-999 is Large). Only the premium total exists by a finer cut: 200-999 total is $9,506 single, $26,655 family (Fig. 1.2). Proposal: apply Large's worker and employer split to the 200-999 total, i.e. hold worker share at Large's value (single 1,468/9,361 = 15.7%, family 6,227/27,280 = 22.8%) and set total to Fig. 1.2. That is derived by me, not published; label it so. |
| `1000p` (NOEMP 6) | Large 200+, Fig. 6.7; totals from Fig. 1.2 (1,000-4,999 and 5,000+) | $1,468 / $7,893 / $9,361 (Large) | $6,227 / $21,053 / $27,280 (Large) | **MISALIGNED.** KFF Large pools 200-999 with 1,000+, so Large is not the 1,000+ mean. Totals for 1,000+ would need an employment-weighted mix of Fig. 1.2's two top cells, and the weights (covered workers in each) are not in the figure. I do not have them, so I would not guess a pooled number. |

Tier. The model uses two tiers, single and family (`esi_ee_contrib_single`, `esi_ee_contrib_family`; `n_mod >= 2` in `08_family_utility.R:131`). It has no employee+1 tier. KFF Section 6 has no employee+1 breakdown in these figures. Family here means "2+ people", which the model uses for every multiperson HIU, while KFF's family tier is a family-coverage plan with 3+ typical enrollment. Flag: a 2-person HIU on the family tier (`EF`, `EPO`, `ECD`) is charged the full family contribution. This is already so in the current model; T2b does not change it but the data-check should not hide it.

**What I can say without guessing.** Two-class (Small/Large) numbers by tier are fully published and I would adopt those as the base. A three-class split on the model's cut points is not published; the Fig. 6.7 Small and Large means are the closest.

## 3. Current flat values versus KFF means

`00_params.R:169` `esi_ee_contrib_single = 1530`; `00_params.R:231` `esi_ee_contrib_family = 7260`. The comments say these are KFF 2025 means ($1,440 and $6,850) grown about 6% to 2026 (1440 x 1.06 = 1,526; 6850 x 1.06 = 7,261). The grown value is a model assumption on growth, not a KFF number.

| | KFF 2025 all firms | Model 2026 flat | Ratio |
|---|---|---|---|
| Single worker contribution | $1,440 (Fig. 6.4) | $1,530 | 1.06 |
| Family worker contribution | $6,850 (Fig. 6.5) | $7,260 | 1.06 |

By size class (2025 dollars; model values are 2026, so compare after deflating by 1.06, or grow KFF by 1.06):

| Class | Single: KFF worker | x1.06 | vs model $1,530 | Family: KFF worker | x1.06 | vs model $7,260 |
|---|---|---|---|---|---|---|
| Small 10-199 | $1,354 | $1,435 | model 7% too high | $8,889 | $9,422 | model 23% too low |
| Large 200+ | $1,468 | $1,556 | model 2% too low | $6,227 | $6,601 | model 10% too high |
| All | $1,440 | $1,526 | about equal | $6,850 | $7,261 | about equal |

Implied employer share in the model. The model has no employer premium, so the "implied employer share now" requires an assumption. If the employer premium were KFF's 2025 employer dollars grown the same 6%: single employer $7,884 x 1.06 = $8,357; model worker $1,530; implied employer share 8,357 / (8,357 + 1,530) = 84.5%. KFF all-firm single share is 7,884 / 9,325 = 84.5%. Family: $20,143 x 1.06 = $21,352; model worker $7,260; implied share 74.6%; KFF all-firm 20,143 / 26,993 = 74.6%. So the flat values match KFF's all-firm means by construction and recover KFF's 84.5% and 74.6% employer shares only because I imposed KFF's own employer dollars. The model stores no employer premium; this is an inference, not a model output.

The flat values hide a large size gap in the family tier: Small-firm workers pay a 34% family share against 23% in Large (computed from Fig. 6.7: 8,889/26,054 and 6,227/27,280; Fig. 6.2 reports 36% vs 23% as average firm-level percentages). Single shares are about equal (14.7% vs 15.7% from Fig. 6.7 dollars; 16% both in Fig. 6.2).

## 4. What would change if T2b replaces the flat values

Flat values are read in these places (found by grep over `choice_model/R`):

| Location | Use |
|---|---|
| `03_singles_data.R:121` | `esi_cost_post = esi_ee_contrib_single * (1 - mtr)`: after-tax cost of the single ESI alternative in utility |
| `03_singles_data.R:127` | `affordable_esi`: the affordability firewall (contribution vs 9.96% of projected income); gates PTC eligibility |
| `07_family_data.R:149-151` | `affordable_family`, `self_aff1`, `self_aff2` inside `fm_ptc_eligibility()`: same firewall for families; also re-run by `eo_family_variant()` (`11_employer_offers.R:105`) after a drop |
| `08_family_utility.R:131-132` | family utility cost vectors `EF*`, `EPO*`, `ECD*` (family contribution by `n_mod`/`n_off`) and singles `S1`, `S2`, `S12`, `SPO*` |
| `13_projection.R:133-134` | projection: scales the flat values by `ix$r * sh_f` (the `HISIM_ESI_SHARE_G` switch) |
| `13b_projection_fast.R:127` | lists the two parameters in the fast-projection key set |
| `11_employer_offers.R` | no direct read. WTP (`eo_wtp`, `eo_s_eval`, `eo_f_eval`) inherits the change through the utility and firewall above, and `eo_drop_probs()` through `dW` |

Consequences to flag:
- Per-worker contributions mean `esi_ee_contrib_*` goes from a scalar in `prm` to a per-row column. Every use above is vectorized-ready (`prm$x` appears inside data.table expressions), but each reference must change. I have not edited anything.
- The affordability test at `03_singles_data.R:127` and `07_family_data.R:149-151` changes meaning with dispersion. A worker with a $3,000+ contribution (6% of covered workers, Fig. 6.13) may fail the 9.96% test where the flat $1,530 passes; a worker with $0 (12%) passes more easily. This moves PTC eligibility on both sides of the 400% line. That is an empirical-meaning change and needs its own flag.
- Cell level. Contribution cells must be defined on the model's size class, but KFF's data stop at Small/Large. Whether to put `lt100` and `100_999` both on Small is an assumption for the lead (section 5).
- Employer-paid premium is not currently in the model at all. It first appears in T1 (ledger) and T2a.

**What T2a needs from this table.** T2a adds the employer-paid premium, net of employer FICA, to taxable wages and `magi_proj` when an offer drops, and puts the same after-tax cash into disposable income and the no-offer V (design doc section 3, T2a). From this table it needs, per holder cell and tier:
1. Employer-paid premium dollars (Table A, "employer" columns), in 2026 dollars on the same 1.06 growth the flat values use.
2. The worker contribution, since what leaves the exclusion is the full premium (employer share plus the Sec. 125 employee contribution, per design 2.(c)). For the wage-increase itself, the gain is the employer share only; the worker contribution stops being deducted, which already enters through the utility cost.
3. Employer FICA 7.65% (not in KFF; statutory). Marginal federal income and payroll rates come from the existing `mtr` (PolicyEngine), which `run_pe.py:307` says omits the employer share and sets dependents to NA (design doc, 2.(c)). Do not use `mtr` for the employer portion.
4. Tier choice per holder (single vs family). This is already determined by `n_mod`/`n_off` for families and `S*` for singles.

Employer dollars by size exist only as Small (10-199) and Large (200+); Table B's `100_999` and `1000p` rows need the mapping decision below.

## 5. Open ambiguities for the lead

1. **Size map.** Is mapping `lt100` to KFF Small (10-199) acceptable, knowing it pushes 100-199 firms into the wrong cell and has nothing for firms under 10? Or should the model's size cut move to 10-199 / 200+ (changes cell definitions in `11_employer_offers.R:158`, and then `offer_min_cell_n` pooling)?
2. **`100_999` straddles KFF's cut.** Choose: (a) Large worker-share applied to the Fig. 1.2 200-999 total (my proposal), (b) assign the whole class to Large, or (c) assign to Small. I did not guess a pooled value.
3. **`1000p` total.** Large (200+) pools in 200-999. A 1,000+ total needs covered-worker weights for the two top Fig. 1.2 cells ($9,663 and $9,207 single; $27,744 and $27,326 family); those weights are not in any local file I opened (KFF Section 3 or the methods may contain covered-worker counts by size; I did not search them).
4. **Distribution versus mean.** Only binned histograms by Small/Large/All exist (Figs. 6.13, 6.14), not percentiles. Should T2b sample from the binned distribution (uniform within bins, with an open $3,000+ and $12,000+ tail that needs a top value assumption) or use size means only? The design doc allows the fallback to means.
5. **Growth to 2026.** The flat values use a 6% growth assumption on the 2025 KFF mean. Keep 6% for the new cells (Table A x 1.06)? KFF 2025 shows premiums up 5% single, 6% family (KFF p. 35, PDF 37), so 6% is a family-premium rate and slightly high for single.
6. **Two-person HIUs on the family tier.** Existing behavior; see section 2. Out of scope for T2b unless the lead wants an employee+1 tier, which no local file supports.
7. **Employer share and the 9.96% test.** If T2b gives dispersion in contributions, the firewall changes with it, and a share of workers who currently pass `affordable_esi` will fail it. The lead should decide whether that interaction is wanted in T2b or a flagged switch.
8. **D41(c) direction.** CBO projects the worker share rising (design doc section 3, T2b). `13_projection.R:130-134` currently holds the share flat at 2026 unless `HISIM_ESI_SHARE_G` is set, and the KFF evidence cited there (family contributions +37% vs premiums +53% over 10 years) implies a falling worker share. KFF Fig. 6.1 shows the single share at 16% and the family share at 26% in 2025, flat over the last few years. This is the design doc's open D41(c) item; the data do not resolve it.
9. **Source access.** KFF PDFs are gitignored and only in the main checkout. If the figures should be citable from the worktree, the lead may want a small committed text extract of Figures 1.2, 6.7, 6.13 and 6.14 (not done here).
