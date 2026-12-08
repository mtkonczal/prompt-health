# Scorecard rows 58313 and 61377: expectations (D28)

December 8, 2026. PROMPT v0.1.10 (`d72`). Written before any `d72` run of these scenarios; companion to `docs/research/decisions/scorecard_58313_61377_decisions.md`.

## What moves from `s14` to `d72`

`d72` = `s14` plus per-member family tier constants, with a joint refit: `beta` 8.295e-4 (s14 1.05e-3, -21%), `un_debt_theta` 0.0255 (0.030), `offer_kappa` 1.695e-4 (2.45e-4, -31%). Same base file (v4), schedules and premiums.

## Row 1: family glitch (s14 mode 1, permanent offers: uninsured -0.84, nongroup +1.12, employer -0.77, Medicaid +0.48, outlay +$10.3B/yr; 3.08M newly eligible)

**Mechanism.** The fix gives a credit to family members whose worker has an affordable self-only offer but unaffordable family coverage. Newly eligible persons are set by the rule and the data, not by parameters, so about 3.1M again. The response is a logit move driven by `beta` times the credit, and the credits are large (thousands of dollars a family), so a 21% lower `beta` shrinks the moves by less than 21%: expect coverage changes 5-15% smaller. Lower `kappa` cuts offers lost (0.075M at s14) to about 0.05M; immaterial. The per-member tier constants change how family members split across tiers and alternatives; sign unknown, treated as noise. The Medicaid gain comes from public-eligible children who move from employer coverage to Medicaid/CHIP when the family leaves the employer plan; it scales with the employer loss, so it stays about 0.6 of the employer change.

**Why uninsured over-responds (mechanism, added after review).** Base-year shifters are fitted by cell over all families, not to the glitch-exposed segment. Among the 3.08M people the fix makes eligible, the s14 base predicted 1.60M uninsured against 0.51M observed, and 1.12M on employer coverage against 2.56M observed (session 15c t8c segment-fit table). With about three times too many uninsured in the exposed segment, the credit has three times as many people to pull out of uninsurance and too few to pull off employer plans. When a segment shifter was added (t8c, not in `d72`), uninsured fell to -0.30M. `d72`'s per-member tier constants do not target this segment, so the over-response should remain.

**Expected values (permanent offers):** nongroup +0.95 to +1.10M; employer -0.65 to -0.75M; uninsured -0.70 to -0.85M; Medicaid +0.40 to +0.48M; outlay change $8.5-10.0B a year (fewer movers but the same credit per mover, about $9k per net nongroup enrollee). Reverse direction: smaller on every margin (at s14 about 80% of the forward size), because the fix-calibrated shifters already absorb the fix.

**Expected verdicts** (targets revised to the 0.91 ramp): nongroup PASS, employer PASS, uninsured FAIL (too large, about 1.7x), Medicaid FAIL (about 4x). Cost reported only; expected about 2x CBO's FY2026 outlay, of which roughly 1.25-1.3x could be the premium vintage. If uninsured passes, the cause would be the lower `beta`; if nongroup fails low, the per-member constants moved families out of the marketplace alternatives, which would be a surprise to report.

## Row 2: Medicaid losers (s14: Switch A s_UN 0.634 FAIL; Switch B s_UN 0.880 PASS)

**Mechanism, Switch A.** Of the 14.9M modeled losers at s14, 9.2M are below 100% FPL, where there is no credit and s_UN is 0.80-0.93; the share there is set by the uninsured versus employer/outside-nongroup shifters, not by `beta`. Between 100% and 200% FPL losers have a subsidized marketplace option; a lower `beta` cuts that take-up, and a lower `un_debt_theta` slightly lowers the cost of being uninsured. Both push s_UN up a little. **Expected s_UN 0.63-0.67: FAIL**, same direction as at s14. The structural cause (the 0-100% FPL mass has no subsidized alternative, and CBO's partial options remove a different, higher-income mix) is unchanged.

**Mechanism, Switch B.** The denied are barred from the credit, so test 1 holds by construction and net unsubsidized marketplace stays near zero. **Expected s_UN 0.87-0.90 and dMKT_unsub / L under 0.01: PASS.**

## Surprises worth stating in advance

- Row 1 cost below $8B with coverage unchanged would mean the per-member constants moved families toward cheaper tiers.
- Switch A s_UN below 0.62 would mean the per-member constants raised marketplace or employer take-up among family losers; it would not be a fix of the structural cause.
