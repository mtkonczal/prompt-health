# Why v0.2 over-responds to the 2026 expiration: diagnostics 1 to 4 (exploratory)

December 11, 2026. EXPLORATORY under D74: not preregistered, no parameter or model code changed, never used to set parameters. Locked config SHA-256 `9ce8923c...d079`. Script `choice_model/validation_v2/08_explore_expiration_mechanisms.R`; tables in `results/validation_v2/exploratory/expiration_mechanisms_*.csv`. Base: the Backcast 1 setup (2025 file, Addendum 1), enhanced schedule to the 2026 statutory schedule. Run time 1.4 minutes.

## What we should do next (recommendation; owner rules)

1. **Run one more exploratory map.** Set θ to 0.25 and 1 (against 0.025), refit β to the same two Tier 1 studies each time, and rerun Backcast 1. Never used to set θ. Stop rule: if either value brings the individual-market change to −22.3% or smaller in magnitude (half the gap to −18%), θ joins the revision as a main lever; if not, it joins for realism only.
2. **Then rule for a preregistered structural revision before Phase 4, not an uncertainty band.** The finish-line product scores extending the enhanced credits. On that policy, the model's response is about 1.5 times (paid enrollment) to 5 times (sign-ups) too large. Carried as a range, nearly all of the range would sit on one side.
3. **Limit the revision to three changes**, each fit only to evidence outside the held-out tests:
   - a consistent cost of going uninsured, so coverage has value against health risk (B1, B2, B4);
   - carry-over of last year's choice, through auto-renewal or a switching cost (A2, A3);
   - keep Medicaid-eligible family members on Medicaid when a family leaves the Marketplace (D6; a code fix that needs a ruling).

   Metal switching (B3) waits for evidence.
4. **Grade only on what hasn't been seen:** the 2021 ARPA backcast and the frozen D81 2027 forecasts. Report the 2018 and 2026 tests side by side, ungraded.

What it would likely do. These are expectations, not results:
- **The map.** Exits concentrate among low spenders. The total probably falls a few points, not to −18%, because the refit β still has to reproduce both studies.
- **The revision.** Carry-over does most of the work. The 2026 change would move toward the high teens if its strength matches published auto-renewal evidence, most at 150–300% FPL. The family fix lowers the modeled rise in the uninsured by up to 0.4M.
- **Policy scores.** The coverage effect of extending the credits would fall, likely below CBO's.
- **What it won't fix.** Gold's sign, the 400%+ base excess, and part of the level gap, since new buyers in 2026 were also far less sensitive than the studies. That remainder goes into the Phase 4 ranges.
- **Cost.** Reopens the lock and delays Phase 4.

## What we've learned

1. **The model does what it was built to do; what it was built on doesn't describe 2026.** v0.2 responds 2.7 to 4.7% per $10/month for singles at 100–400% FPL, at or below the two studies it was fit to (5.7 to 6.9). 2026 enrollees responded 0.7 to 1.5. The over-response is not a coding or transport error: it is the gap between the literature's elasticities and 2026 behavior.
2. **In the model, insurance is worth less than being uninsured, and calibration constants hold enrollment up.** Uninsured people pay about 8% of their bills in every health state, so no metal tier beats being uninsured for about 99% of subsidized singles. Nothing ties a person's enrollment to their health risk. People sit close to indifference, exits are flat across spending (22 to 34%), and a price rise tips them out. This one mechanism covers three candidate causes (A2, B2, B4).
3. **It isn't only stickiness among people already enrolled.** In 2026 OEP, new consumers fell 12.8% and returning consumers 3.3%. New buyers were also far less price sensitive than the studies imply.
4. **The real 2026 response ran through metal switching; the model's runs through dropping coverage.** OEP: bronze +26%, silver −28%, gold +24%. Model at 2025 prices: bronze −9%, silver −35%, gold −46%, with about 90% of exits going uninsured. Real 2026 prices turn bronze positive (+9%) but leave gold collapsing and the total unchanged.
5. **Three suspects are cleared.** Premium feedback (about 1 point of the 8.5-point miss), the 2026 price and benchmark path (−25.7% at real prices), and, from earlier work, the 400%+ base composition and measurement timing (bounded).
6. **One likely model artifact.** Expiration cuts family Medicaid/CHIP by 0.42M, because the all-uninsured family alternative takes eligible children with it. Not fixed (lock).

What this means for a fix: no single parameter closes the miss. A revision has to give insurance real value against health risk, let enrollees differ in how much they value coverage (or carry over last year's choice), and let metal switching absorb price changes. It must be preregistered and graded on tests not yet seen: the 2021 ARPA backcast and the frozen 2027 forecasts.

Stop rule (from the script header): closed once the five tables are written and each of C1, A1, C2, A2, D4, B2 and B4 (cause labels on the "Current question" tab) is marked ruled in, ruled out or unresolved with its number. This memo does that.

## 1. Premium feedback (C1): ruled out

| Run | Marketplace | Individual market | Uninsured |
|---|---|---|---|
| Premiums re-solved (graded Backcast 1) | −28.1% | −26.5% | +15.6% |
| Gross premiums frozen at 2025 | −28.6% | −25.5% | +15.5% |

The solved run raises the silver factor 8.8% (standard-claims factor 7.4%). Feedback accounts for about 1 point of the 8.5-point miss against KFF's −18%.

## 2. First stage and response by FPL band (A1, C2)

Marketplace enrollees at baseline, net silver premium change per month, and the modeled percent change per $10/month (solved run). OEP is the 2025 to 2026 change in plan selections.

| FPL band | Singles: $/month | Singles: % change | Singles: % per $10 | Families: $/month | Families: % change | Families: % per $10 | OEP % change |
|---|---|---|---|---|---|---|---|
| 100–150 | +43 | −11.7 | 2.7 | +95 | −23.8 | 2.5 | −1.8 |
| 150–200 | +92 | −43.5 | 4.7 | +176 | −37.4 | 2.1 | −5.1 |
| 200–250 | +112 | −43.5 | 3.9 | +255 | −33.6 | 1.3 | −5.3 |
| 250–300 | +132 | −44.4 | 3.4 | +250 | −24.8 | 1.0 | −7.5 |
| 300–400 | +104 | −41.1 | 3.9 | +207 | −15.1 | 0.7 | +7.4 |
| 400–500 | +373 | −54.7 | 1.5 | +1,131 | −62.6 | 0.6 | −44.4 |
| over 500 | +80 | −13.9 | 1.7 | +352 | −19.2 | 0.5 | −27.0 |
| All | +85 | −28.1 | 3.3 | +256 | −28.1 | 1.1 | −5.8 |

- **A1, ruled in as the source of the level.** For singles at 100–400% FPL the model responds 2.7 to 4.7% per $10/month, at or below the 5.7 to 6.9 implied by the two Tier 1 studies. The model is not more price sensitive than the literature it was built on; the literature is several times more price sensitive than 2026 enrollees were (0.7 to 1.5 per $10/month).
- **C2, mostly ruled out.** A first stage overstated by a factor of four would be needed to close the gap; the modeled singles' change ($85/month, $1,020/year) is in line with the $986/year in the graded first-stage file. Unresolved detail: the model's measure is the net silver premium, not the premium actually paid, so it is not directly comparable with KFF's projected +114% in average premium payments.

## 3. Who exits (A2, D4)

Singles, baseline Marketplace mass 7.89M, solved run.

| Baseline Marketplace probability | Mass (M) | Exit rate | Share of exits |
|---|---|---|---|
| under 0.25 | 0.35 | 57.7% | 9.1% |
| 0.25–0.5 | 0.58 | 69.7% | 18.3% |
| 0.5–0.75 | 1.15 | 59.1% | 30.6% |
| 0.75–0.9 | 1.20 | 41.7% | 22.6% |
| 0.9 and over | 4.60 | 9.4% | 19.4% |

| Expected spending quintile | Q1 (lowest) | Q2 | Q3 | Q4 | Q5 (highest) |
|---|---|---|---|---|---|
| Exit rate | 22.0% | 34.1% | 32.1% | 29.4% | 23.0% |

| Age | 19–34 | 35–49 | 50–64 |
|---|---|---|---|
| Exit rate | 29.8% | 31.7% | 22.4% |

- **A2, ruled in.** 42% of baseline single Marketplace mass sits below a 0.9 enrollment probability and produces 81% of exits.
- **D4, ruled in (singles).** Exits barely vary with expected spending: there is no adverse-selection gradient. About 90% of single exits go to uninsured and 4% to employer coverage.
- **Tiers (net, singles):** bronze −1.7%, silver −37.6%, gold −47.5%.
- **Families, unresolved, possible artifact.** Family exits total 2.53M, but family uninsured mass rises 2.56M because family Medicaid/CHIP mass falls 0.415M (mostly at 100–200% FPL). Under review.

## 4. Money-metric values, subsidized singles (B2, B4)

The annual dollar charge that would make each metal exactly as good as being uninsured. Negative means uninsured is better by that amount. "Structural" leaves out the calibrated shifters; "with shifters" includes them. Weighted medians over baseline Marketplace enrollees with credit eligibility (3.56M).

| FPL band | Bronze, structural | Silver, structural | Gold, structural | Silver, with shifters | Share where silver is structurally worse than uninsured |
|---|---|---|---|---|---|
| Enhanced credits | | | | | |
| 100–150 | −$2,090 | −$157 | −$1,130 | +$1,380 | 76% |
| 150–200 | −$1,990 | −$821 | −$1,350 | +$572 | 93% |
| 200–250 | −$1,450 | −$2,210 | −$1,730 | −$604 | 100% |
| 250–300 | −$1,990 | −$3,500 | −$2,840 | −$806 | 100% |
| 300–400 | −$3,660 | −$5,460 | −$4,490 | −$1,820 | 99% |
| Statutory credits | | | | | |
| 100–150 | −$2,090 | −$629 | −$1,510 | +$875 | 89% |
| 150–200 | −$2,150 | −$1,830 | −$2,350 | −$559 | 98% |
| 200–250 | −$2,210 | −$3,760 | −$3,080 | −$2,070 | 100% |

Bronze is structurally worse than uninsured for 99.8% of these enrollees. One dollar is worth 0.13 to 0.27 index units per $100 at the median (100–300% FPL).

- **B2 and B4: ruled in, and broader than hypothesized.** Not only bronze: no metal tier has positive structural value over uninsured for nearly any subsidized single. In the model, enrollment rests entirely on the calibrated shifters.

Peer correction: comparing each metal with uninsured one pair at a time leaves out the Marketplace nest's inclusive value (at most 0.5·ln 3 ≈ 0.55 index units, about $200 to $400 a year). That is why "silver with shifters" can be negative where enrollment is still likely. The structural result does not depend on it. Rough arithmetic for a single at 250% FPL: uninsured cost ≈ (0.062 + 0.025 × 0.625 × 0.938) × spending ≈ 0.077 × spending, and the cap binds only above about $490,000. So being uninsured costs less than silver's premium plus out-of-pocket spending in every health state up to about $140,000 of spending.

## 5. Real 2026 prices (tier substitution): ruled out for the total, partly in for the tiers

Script `09_explore_2026_prices.R`, added after the peer read. Same 2025 base. Gross premiums are rescaled by state benchmark growth: the Exchange PUF age-21 mean for HealthCare.gov states (+29.7%), and KFF's +17% for state-based Marketplaces and Illinois. Weighted growth is +25.7% (KFF national: +26%). 2026 tier ratios come from `choice_model/data/exchange_py2026_state_tiers.csv`. Plan designs stay at 2025. Premiums are held at factor 1, with no model feedback on top of observed prices.

| Arm | Individual market | Bronze | Silver | Gold |
|---|---|---|---|---|
| A. Statutory, 2025 prices | −25.5% | −8.6% | −35.3% | −46.3% |
| B. Enhanced, 2026 prices | +0.6% | +14.9% | −4.9% | +11.6% |
| C. Statutory, 2026 prices | −25.7% | +9.4% | −40.4% | −44.5% |
| Observed | −18% (KFF, paid) | +25.9% | −28.0% | +24.1% (OEP selections) |

By FPL band (Marketplace persons, arm C against OEP): 100–150% −16.5 vs −1.8; 150–200% −38.0 vs −5.1; 200–250% −29.1 vs −5.3; 250–300% −23.7 vs −7.5; 300–400% −11.8 vs +7.4.

Stop rule result: the individual-market change stays beyond −23%, so the price channel is **ruled out** as the cause of the total miss. Real prices do turn bronze's sign right (+9% against +26%) and cut the over-response at 200–400% FPL by 6 to 14 points. Gold still collapses (−44.5% against +24%).

## 6. Interpretation

**Agreed with the peer (Opus, read-only):**
- The model carries the literature's per-dollar response because D82a fits β to it. The miss lies between the two transported studies and 2026 behavior, not in the transport code.
- In this model, the "logit shape" cause (A2) and the "cheap uninsurance" cause (B2, B4) are one mechanism. Because insurance has no structural value, nothing ties a person's enrollment probability to their health risk. Exits are flat across spending, and probability mass sits in the elastic middle. The 81% figure for exits below a 0.9 probability is the logit's p(1−p) at work, not independent evidence.

**Corrections the peer made to my first reading:**
- "Incumbents are less price sensitive" is too narrow. OEP new consumers fell 12.8% (4.13M to 3.60M) and returning consumers 3.3% (20.19M to 19.53M). Even new buyers responded at roughly 1.3% per $10 a month, against the literature's 5.7 to 6.9. New-consumer flows are confounded, so treat this as suggestive.
- Much of the observed response was metal switching (bronze and gold up, silver down). The model sends the shock to uninsured.

**Open:**
- The family Medicaid/CHIP decline (0.42M) is most likely an artifact: the all-uninsured family alternative (`08_family_utility.R:50`) drops eligible children. It also inflates the modeled uninsured increase. Not fixed (lock).
- Gold's wrong sign is unexplained. Plan designs held at 2025 are one candidate.

| Cause | Status |
|---|---|
| C1 premium feedback | Ruled out (1 of 8.5 points) |
| C2 first stage and 2026 prices | Ruled out for the total; partly in for the tiers (bronze) |
| A1 literature transport | Ruled in: the source of the level |
| A2 marginal-buyer shape, B2 and B4 no risk value | Ruled in as one mechanism; size of its contribution not measured |
| D4 who exits | Ruled in: no selection on spending; exits go about 90% to uninsured |
| Family Medicaid/CHIP decline | Unresolved, likely artifact |

Stop rule met. A next diagnostic needs its own question and stop rule. The peer proposed a θ map ({0.25, 1}) with β refit to the D82a gate. If neither value closes half the gap (an individual-market change of −22.3% or smaller in magnitude), A1 stands as a documented transport limitation.

Sources: KFF quick take on 2026 premiums, https://www.kff.org/quick-take/aca-insurers-are-raising-premiums-by-an-estimated-26-but-most-enrollees-could-see-sharper-increases-in-what-they-pay/ ; CMS 2025 and 2026 OEP state, metal level and enrollment status PUFs (`data/raw/cms_oep_*`).

## Addendum, December 11, 2026: θ map (EXPLORATORY)

EXPLORATORY under D74: not preregistered, never used to set θ or β, locked config unchanged (SHA-256 `9ce8923c...d079` verified in the script), no model code edited. Script `choice_model/validation_v2/10_explore_theta_map.R`, run once (247 minutes, exit 0). Tables in `results/validation_v2/exploratory/theta_map_*.csv`; raw fit traces and backcast tables in `choice_model/output/theta_map/`.

**Stop rule result: θ stays in for realism only.** Neither value meets the rule. At θ = 0.25, β refits and both Tier 1 targets pass, but the expiration response gets larger (−28.1%), not smaller. At θ = 1 the individual market falls −17.2%, close to KFF's −18%, but no β between 10 and 300 passes CommCare, so that run doesn't count.

**Method.** For each θ, β (single = family) was refit to CommCare and pooled Tebaldi with the D82a household loss, grid, boundary search and selection rule, copied from `01_fit_literature_elasticities.R` with θ as an argument. The offer κ slopes were not refit. The fit evaluates household moments at the Phase 2 κ, as D82a did; at the control, the moments at the locked κ are identical (gap 0). The backcast uses the locked κ. When the D82a grid (35 to 85) held no passing β, the same procedure ran on 10 to 300. Backcast 1 then reran on the 2025 base with β and θ overridden on the locked config, premiums re-solved, as graded. The control reproduces both locked results: β = 58.6222265538123 and −26.4786%.

| θ | Refit β | CommCare [−27, −24] | Tebaldi [−6.68, −4.68] | Individual market (KFF −18%) | Marketplace | Marketplace >400% [−55, −35] | Uninsured | Silver factor |
|---|---|---|---|---|---|---|---|---|
| 0.025 (control) | 58.62 | −27.0 pass | −5.00 pass | −26.5% | −28.1% | −31.4% | +15.6% | 1.088 |
| 0.25 | 82.11 | −27.0 pass | −5.48 pass | −28.1% | −28.8% | −42.2% | +16.3% | 1.176 |
| 1 | 237.3 (best failing) | −17.2 **fail** | −5.61 pass | −17.2% | −19.4% | −40.3% | +9.2% | 1.146 |

At θ = 1, CommCare peaks at −17.5 near β = 150 and then declines. The age-gradient gate passes at every θ.

Marketplace persons by FPL band, % change (base masses drift across θ within shifter cells; see the caveats below):

| FPL band | OEP | θ 0.025 | θ 0.25 | θ 1 |
|---|---|---|---|---|
| <100 | −44.5 | −3.2 | −6.5 | −8.0 |
| 100–150 | −1.8 | −16.8 | −17.7 | −12.9 |
| 150–200 | −5.1 | −40.6 | −38.3 | −21.8 |
| 200–250 | −5.3 | −38.0 | −34.5 | −17.1 |
| 250–300 | −7.5 | −32.3 | −30.2 | −17.1 |
| 300–400 | +7.4 | −21.8 | −18.5 | −10.7 |
| 400–500 | −44.3 | −60.0 | −70.9 | −53.4 |
| over 500 | −27.0 | −17.9 | −26.1 | −28.6 |
| All | −5.8 | −28.1 | −28.8 | −19.4 |

| | OEP selections | θ 0.025 | θ 0.25 | θ 1 |
|---|---|---|---|---|
| Bronze | +25.9% | −3.3% | −7.2% | +2.7% |
| Silver | −28.0% | −37.3% | −36.3% | −27.3% |
| Gold | +24.1% | −46.2% | −45.8% | −35.2% |
| Single exits, spending Q1 / Q2 / Q3 / Q4 / Q5 | | 22.0 / 34.1 / 32.1 / 29.4 / 23.0 | 26.6 / 37.8 / 34.4 / 27.4 / 12.4 | 30.6 / 33.4 / 16.7 / 10.4 / 9.2 |
| Silver structurally worse than uninsured, subsidized singles (enhanced) | | 88.4% | 55.2% | 11.7% |
| Every metal structurally worse than uninsured | | 88.3% | 51.3% | 9.0% |

(The 88% share at the control is silver alone; the 99% figure in section 4 was bronze.)

### What this shows

Raising θ does what section 4 predicted for selection. Silver stops being dominated by uninsurance, and exits now fall with expected spending (Q5 exits drop from 23% to 9%). It doesn't fix the total, because the Tier 1 studies bind. As coverage gains value, people sit further from indifference, and β has to rise to hold the studies' local price response: at the same β = 57.6, CommCare is −26.8 at θ = 0.025, −23.7 at 0.25 and −15.6 at 1 (from the fit traces). At θ = 0.25 the higher β wins. At θ = 1 no β can reproduce CommCare.

So the model can match the 2026 total or the CommCare study, not both. With the spread in coverage value large enough to damp the 2026 response, it also caps the response to a $468 charge below 200% FPL. Three misses survive at every θ: gold still collapses (−35% against +24%), bronze barely moves (+2.7% against +26%), and the 150–300% FPL bands still overshoot OEP by 10 to 36 points.

### Peer read (Opus, read-only, no R)

The peer found no bug. Verified from files: the controls reproduce; base Marketplace, uninsured and Medicaid totals are stable across θ (16.87M, 16.82M, 16.74M Marketplace); the structural money metric does not depend on β (β multiplies both sides), and censoring is zero. Caveats the peer raised, which I checked:

- **Loss ratio (most important).** θ = 0.025 descends from a calibration that put the base pool's loss ratio near insurers' experience (`00_params.R`, comment at lines 137 to 144). The fit's `market_loss_ratio` moment rises from 1.047 at the control to 1.253 at θ = 0.25 and 1.330 at θ = 1 (fit traces, verified). A high-θ world is inconsistent with observed premiums unless spending or κ moves too. The backcast hides this because the premium loop normalizes by each run's own base ratio.
- **Within-cell drift.** Shifters calibrate 3 age × 5 FPL cells, so sub-bands move across θ: 400–500% base mass goes 0.78M, 0.86M, 1.13M, and 200–250% goes 1.55M to 2.03M. The by-band rows compare somewhat different populations.
- **Definitions.** The quintile table counts a move to off-exchange coverage as an exit. At θ = 1, singles in Q3 to Q5 exit 0.58M, of whom 0.22M go uninsured; the rest go to off-exchange plans or ESI (not split by quintile in the outputs).
- **θ = 0.25 mechanism, inference only.** Selection and the higher β probably compound: low spenders leave, the silver factor rises from 1.088 to 1.176, and unsubsidized enrollees above 400% pay the full increase (that band goes from −31.4% to −42.2%). The files can't separate the two channels; a premium-frozen run at θ = 0.25 would.
- **Small unexplained detail.** At θ = 0.25, two bands' enhanced bronze medians sit at exactly −$990 and −$1,000, which suggests a mass point. Probably harmless.

The map stops here. Further diagnostics (a premium-frozen θ = 0.25 run, or the coverage-value density of the CommCare pool at θ = 1) need an owner question and stop rule first.
