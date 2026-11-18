# Child mortality: future methodology improvement

Recorded 29 October 2026 following the review of `SPI.D1.5.CHLD.MORT`.
Status: **future improvement; no methodological option selected or implemented**.

Review what constitutes two qualifying observations and which date places
an observation within the scoring window. These choices should be stated
explicitly before changing them. The latest-year reporting-lag allowances
also need reconciliation with the written five-year criterion.

This follow-up is separate from the demonstrated defect that makes half
credit unreachable: the supposed ten-year branch reuses the short cutoff.
The [28 October evaluation](../.cg-docs/brainstorms/2026-10-28-child-mortality-scoring.md)
documents that defect and an isolated, in-memory correction. Recording this
improvement does not approve that correction, the proposed implementation
plan, or a release.

## What the previous-vintage pipeline actually did

The preserved [data-preparation notebook](../02_programs/01-SPI_data_prep.Rmd),
chunk `aki_3.3`, was checked against historical baseline `25b534706ff6`.
The previous 202511 vintage has reference year 2024.

| Question | Implemented legacy behavior | Future decision |
|---|---|---|
| What are "two indicators"? | Count qualifying source rows by economy and require at least two. No distinct-survey, distinct-series, distinct-year, or independence requirement. Several retrospective estimates from one survey can satisfy the threshold. | Define whether the unit is an accepted estimate, a distinct reference period, a distinct survey/series, or an independent source. Specify any deduplication key. |
| Which date defines "within"? | Full credit accepts either series year or indicator reference year. The half-credit branch uses series year only. | Specify the applicable date for surveys and vital statistics, missing-date handling, and whether both tiers use the same date rule. |
| Does five years always mean five? | Use maximum ages of five years for 2004–2022, six for 2023, and seven for 2024. | Retain and document lag allowances, or adopt fixed five- and ten-year cutoffs and quantify that additional change. |
| What if there is exactly one qualifying observation? | Award zero when neither two-observation threshold succeeds. | State the residual zero category explicitly; the written "no data" wording omits this case. |

The notebook filters for under-five mortality, total sex, and
`Observation.Status == "Included in IGME"`. This is its operational
definition of a qualifying source record. It does not independently
reassess IGME quality.

`date` is the first four characters of `Series Year`; `ind_date` is the
first four characters of `TIME_PERIOD`, converted to numeric years. A date
qualifies when its age is between zero and the cutoff, inclusive. Future
dates are excluded for that date test. If both dates qualify, the row is
still counted once.

The comment says surveys should use survey year and vital statistics should
use indicator year. The executable full-credit expression applies **either
date to every row**; it does not branch on source type. The indicator date
describes the mortality reference period and should not be assumed to be a
publication date merely because the comment calls it a report year.

The supposed ten-year branch uses the same five-/six-/seven-year cutoff
and only series year. Its qualifying rows are therefore a subset of those
in the full-credit branch, which is checked first. This is why half credit
is unreachable in the legacy implementation.

## Relationship to the active implementation

The active [reader and scorer](../R/dim1_5.R) preserve row counting and the
scoring date asymmetry. The active reader prefers `REF_DATE` when present,
falling back to `TIME_PERIOD`. It also explicitly filters total wealth
quintile and nonmissing `OBS_VALUE`; those two filters are not explicit in
the legacy reader. These reader differences must be held fixed or measured
separately when comparing methodologies.

Changing only the long-branch cutoff to ten restores half-credit
reachability while preserving these other conventions. It does not resolve
the observation-unit or date questions, and retaining six-/seven-year short
windows is not a literal fixed-five-year interpretation of the written rule.

## Work required before adopting an improvement

1. Agree on the observation unit and applicable date by source type. Check
   the IGME metadata, retrospective estimates from one survey, and records
   without a series year. Do not infer independence from different rows or
   deduplicate solely on years truncated from more precise reference dates.
2. Write one scoring specification covering both tiers, precedence,
   inclusive boundaries, lag allowances, missing/future dates, and the
   zero/one-observation cases. Add hand-calculated tests before changing code.
3. Evaluate each proposed change separately against identical inputs and
   reference years, including a comparison against the narrow cutoff-only
   correction. Do not bundle a new counting unit, date rule, and lag rule
   into one unexplained difference.
4. Recompute both retained input vintages and their complete historical
   series. Report changed country-years by year and economy, score and trend
   revisions, Pillar 1 and overall effects, ranks, quintiles, aggregates, and
   missingness. Separate past estimates from the new reference year and
   separate methodology effects from source refreshes and E6 matching.
5. Document the selected rule and historical revisions for the Working
   Group, obtain the relevant methodology decision, and integrate exact
   replication exceptions. Preserve old releases, immutable fixtures, and
   the legacy notebook. Use normal release review before promotion.

## Existing evidence and its limits

The 28 October audit measured the narrow ten-year correction as 196 changed
indicator cells in the 202511 series and 201 in the retained 202611 preview.
The latter comprises 190 past-year cells for 2004–2024 and 11 cells for 2025.
Those figures retain the legacy counting, date asymmetry, and recent-year
allowances.

With those other rules retained, using either date for the corrected
ten-year branch changes another 149 historical cells in 202511 and 153 in
the 202611 preview. These are scenario-specific sensitivity results, not
estimates of the effect of independent-source counting or fixed five-year
short windows. Those alternatives still require a separate calculation;
they could reduce existing full-credit scores as well as increase others.

The [audit script](../.cg-docs/brainstorms/2026-10-28-child-mortality-audit/audit.R)
and dated evaluation identify inputs, hashes, assumptions, and results.
Bulk audit outputs under `replication/` and the exact current IGME CSV are
local-only. This documentation update does not rerun or revise that evidence.
