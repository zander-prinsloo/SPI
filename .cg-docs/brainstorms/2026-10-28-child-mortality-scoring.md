---
date: 2026-10-28
title: "Child mortality scoring: unreachable half credit and proposed correction"
status: draft
recommended-approach: "Replace the long-branch cutoff with a fixed 10 years"
test-gap: missing-test
tags: [spi, child-mortality, scoring, methodology, replication]
---

# Child mortality scoring evaluation

The colleague's central claim is correct. The half-credit outcome in
`score_child_mortality()` is logically unreachable, the defect is present in
the legacy notebook, and neither of the two principal supplied snapshots
contains a child-mortality score of 0.5. This is a discrepancy between the
written scoring rule and its implementation, rather than an error introduced
when the notebook was ported to functions.

The recommended correction is to replace `rec_window` with `10` **only in
the long-window branch**. This restores the stated ten-year cutoff while
preserving the other existing scoring choices. The proposal has been
evaluated in memory; production code, configuration, fixtures, and retained
release outputs have not been changed.

**Follow-up recorded 29 October 2026:** The
[future methodology improvement](../../docs/child-mortality-methodology-improvements.md)
captures the legacy observation-unit and date conventions, recent-year lag
allowances, and the decisions and revision analysis needed before changing
them. No broader method or implementation plan has been approved by this
documentation request.

## Evidence and scope

This evaluation uses repository revision
`562a59683705d0d66a3802d079b48e6c8a71165f` and the local inputs present on
28 October 2026. The two principal snapshots are:

| Snapshot | Reference years | Supplied output | IGME input used for counterfactual |
|---|---|---|---|
| 202511 | 2004–2024 | `03_output_data/SPI_data.csv` | `UNICEF-CME_DF_2021_WQ-1.0-download.csv` |
| Retained preliminary 202611 | 2004–2025 | `replication/spi-rep/preview-p0p1/SPI_data.csv` | `UN IGME 2025.csv` |

The second snapshot is the retained provisional review build described in
[the replication guide](../../replication/README.md), not an approved release.
The filenames identify the exact inputs; their names should not be interpreted
as the dates of all observations they contain. The large current IGME input
is local-only, so reproducing the audit from a fresh clone requires obtaining
that input separately.

The [published World Bank technical documentation](https://worldbank.github.io/SPI/technical-documentation-of-spi-indicators.html)
defines full credit for at least two qualifying observations in the shorter
five-year period, and half credit for at least two in the longer ten-year
period. It identifies IGME model inclusion as the quality criterion. The
same scoring tiers appear in
[`01-SPI_data_prep.Rmd`](../../02_programs/01-SPI_data_prep.Rmd:1141),
the later release methodology tables, and the comments in
[`R/dim1_5.R`](../../R/dim1_5.R:281).

The published page also contains the faulty long-branch expression in its
embedded legacy code. The text and the implementation were already
inconsistent in that earlier public documentation.

## Why 0.5 cannot be returned

For reference year `t`, let `r` be the current short cutoff: 7 years in the
latest reference year, 6 in the preceding year, and 5 otherwise. For each
prepared IGME row, define:

- `S`: its series/survey year falls between `t - r` and `t`, inclusive.
- `I`: its indicator reference year falls between `t - r` and `t`, inclusive.

The current full-credit branch counts rows satisfying `S OR I`. The supposed
ten-year branch counts rows satisfying `S` using **the same `r`**. Hence
every row counted in the second branch is counted in the first:

```text
count(S) <= count(S OR I)
count(S) >= 2 implies count(S OR I) >= 2
```

The final `case_when()` checks full credit first. Whenever the half-credit
condition could succeed, full credit has already succeeded. This remains
true in the 6- and 7-year grace windows. Missing dates do not create an
exception: a true `S` makes `S OR I` true even if `I` is missing, while the
counting code ignores missing results. Both branches group the same input
by `iso3c` and join on the same country-year keys.

The relevant expressions are in
[`score_child_mortality()`](../../R/dim1_5.R:349), especially the long
branch at line 383 and the final priority order at line 399. The legacy
notebook repeats the faulty expression at
[line 1213](../../02_programs/01-SPI_data_prep.Rmd:1213).

As an execution check, the audit extracts and runs the notebook's actual
scoring loop on the same prepared data supplied to the current function.
The two agree in all 4,200 input-economy/year cells for 202511 and all 4,400
for 202611. Thus agreement with that legacy implementation establishes
replication, but cannot establish compliance with the written rule.

## Observed distributions and proposed impact

| Supplied snapshot | Score 0 | Score 0.5 | Score 1 | Country-year cells |
|---|---:|---:|---:|---:|
| 202511 | 995 | 0 | 3,562 | 4,557 |
| Retained 202611 preview | 983 | 0 | 3,791 | 4,774 |

The archived `tests/fixtures/SPI_data.csv` and the local rebuilt
`replication/spi-rep/final/SPI_data.csv` also contain only 0 and 1 for this
indicator. These checks concern `SPI.D1.5.CHLD.MORT`, not the dimension
average, which can take intermediate values for other reasons.

Changing only the long cutoff to 10 gives:

| Measure | 202511 inputs / end year 2024 | 202611 inputs / end year 2025 |
|---|---:|---:|
| Changed country-year indicator cells | 196 | 201 |
| Economies affected somewhere in the series | 46 | 48 |
| Changed cells in the latest reference year | 16 | 11 |
| Changed cells with an available overall SPI score | 135 | 141 |
| Changed cells whose overall SPI remains missing | 61 | 60 |

Every change is **0 → 0.5**. Existing full-credit scores are preserved.
The affected history begins in 2005 in both vintages; 2004 is unchanged.
These are separate counterfactuals using each vintage's own input and end
year, not 397 distinct changes to a single release.

The current reader already contains the E6 country-code matching correction.
Against the old supplied 202511 output, its unpatched scores differ in 63
cells: all 21 years for each of Netherlands, Türkiye, and Kosovo. The audit
verifies that these keys and values exactly match the existing E6 exception
fixture. They are excluded from the cutoff-effect counts above. For the
202611 preview, the current unpatched scorer matches every supplied
child-mortality cell. This prevents attributing an existing country-matching
change to the newly identified cutoff defect.

The 2025 economies receiving half credit under the narrow correction are
Benin, Burkina Faso, Burundi, Colombia, Haiti, Indonesia, Myanmar, Namibia,
Papua New Guinea, Saudi Arabia, and Togo.

For 2024 they are Angola, Burundi, Cambodia, Chad, Colombia, Republic of
Congo, Egypt, Guinea-Bissau, Guyana, Haiti, Morocco, Myanmar, Namibia,
Papua New Guinea, Sudan, and Uganda.

One concrete example is Angola in the 202511 input: five accepted rows from
the 2015–2016 DHS have series year 2015. For reference year 2024 they fall
outside the seven-year short window but inside ten years. The current score
is 0; the proposed score is 0.5. The five rows are estimates for different
mortality reference periods from one survey, not five independent surveys.

## Effect on the index

[`R/index.R`](../../R/index.R:187) averages the five D1.5 indicators, uses
that average for Pillar 1, and gives Pillar 1 one fifth of overall SPI.
Consequently, for a changed indicator cell:

```text
Dimension 1.5 change = 0.5 / 5       = 0.1 on its 0–1 scale
Pillar 1 change      = 100 × 0.1     = 10 points on its 0–100 scale
Overall SPI change   = 100 × 0.1 / 5 = 2 points on its 0–100 scale
```

This was verified by executing the actual index builder before and after
the isolated correction, using each supplied snapshot's existing population
and metadata offline. Before correction, both rebuilt overall series match
their supplied `SPI_index.csv` values within `1e-10`; the largest difference
is floating-point noise of approximately `1.42e-14`. After correction, every
available affected overall score rises by exactly two points to numerical
tolerance. All 16 affected latest-year 2024 scores and all 11 affected
latest-year 2025 scores have an available overall score.

Holding everything else in the retained preview fixed, Togo's 2025 overall
score rises from approximately 62.7 to 64.7, and its rank improves from 125
to 114. Across that latest-year comparison, 57 economies' ranks change,
including economies with unchanged scores displaced by others. This is an
isolated methodology counterfactual, not a forecast of the next release,
which may also incorporate other approved changes.

## Proposed fix and alternatives

The smallest correction in the `temp_10` block is:

```diff
     # 10-year window: use survey year only
     temp_10 <- mort_data %>%
-      dplyr::mutate(frequency = ((reference_year - as.numeric(date)) <= rec_window) &
+      dplyr::mutate(frequency = ((reference_year - as.numeric(date)) <= 10) &
         (reference_year >= as.numeric(date))) %>%
```

This keeps the recent 5/6/7-year rule, quality filters, two-row threshold,
date fields, missing-data behavior, and full-credit precedence. It uses the
existing inclusive age-boundary convention: an observation exactly ten
years old qualifies; one eleven years old does not. No source acquisition
or schema change is needed. Implementation effort is small, although
release validation and revision documentation extend beyond a one-line edit.

The written rule does not completely settle several adjacent choices.
Their empirical consequences should be visible before selecting a broader
revision:

| Approach | Total changed cells versus unpatched scorer: 202511 / 202611 | Additional cells versus narrow fix | Assessment |
|---|---:|---:|---|
| Fixed 10 years, current series-year-only long branch | 196 / 201 | 0 / 0 | Recommended for this defect: smallest attributable correction |
| Fixed 10 years, either date in both branches | 345 / 354 | 149 / 153 | More consistent date treatment, but changes another existing choice |
| Long window 10/11/12 using the same recent-year grace increments | 199 / 208 | 3 / 7 | Requires an explicit decision to extend the half-credit window |
| Fixed 12-year long window in all years | 233 / 244 | 37 / 43 | Copies the poverty indicator's convention; not justified by the child-mortality rule alone |

All alternatives are computationally straightforward. Their material
difference is methodological scope and the resulting revision burden,
rather than speed or maintainability. Either-date treatment adds no further
changes in the latest year of either vintage, but changes historical scores.
Applying grace to the long window adds two latest-year changes in 2024 and
seven in 2025.

The following details need explicit wording in any revised methodology:

1. **What counts as an observation.** The code counts accepted source rows,
   including several retrospective estimates from one survey. The rule does
   not explicitly require two distinct surveys, two distinct series years,
   or two independent sources. Those are different scoring rules. The audit
   finds no exact duplicate input rows. Four rows per input repeat a
   combination of economy, series name, series year, and truncated indicator
   year beyond its first occurrence, but their raw dates/age groups differ.
   Deduplicating on those truncated keys would discard distinct source
   observations.
2. **Which date applies.** `date` is extracted from `Series Year`, while
   `ind_date` comes from `REF_DATE` when present, otherwise `TIME_PERIOD`.
   The legacy comment calls the second an indicator report year; the source
   examples show it represents the period of the mortality estimate, and
   should not be assumed to be a publication date. The current short branch
   uses either date; the long branch uses only series year. Both inputs
   contain 84 accepted rows without a series year. Restoring a ten-year
   cutoff alone does not resolve that asymmetry.
3. **Lag and endpoints.** State whether the long window is fixed at ten
   years, grace-adjusted for the last two years, or otherwise lag-adjusted.
   The legacy note mentions poverty estimates and is insufficient evidence
   for a particular child-mortality extension. State the inclusive age
   comparator explicitly, rather than silently changing to ten integer
   calendar labels.
4. **The residual zero category.** The prose specifies no qualifying data
   as zero but omits the case of exactly one qualifying observation. The
   implementation gives zero whenever neither two-observation threshold is
   reached. A revised description should state this explicitly.

These issues do not weaken the proof that half credit is unreachable today.
They limit the stronger claim that one changed constant resolves every
possible ambiguity in the methodology. The recommendation is to separate
the demonstrated defect from any broader scoring redesign.

## Verification and implementation handoff

The audit uses 16 explicit, hand-calculated cases covering full credit, half
credit, insufficient observations, mixed recent/older observations, inclusive
five- and ten-year boundaries, age eleven, the 6/7-year grace windows,
indicator-date-only qualification, future dates, and missing dates. The
current scorer disagrees with six expected half-credit cases; the in-memory
one-line correction passes all 16. An independently implemented count-based
oracle agrees with the patched function on both real input vintages.

The production scoring tests currently cover the IGME reader and country
matching but have no direct test of `score_child_mortality()`. The validation
suite accepts all values in [0, 1], and vintage comparisons use the faulty
historical outputs. These checks can all pass while half credit remains
unreachable. The gap is a missing rule-based scoring test, combined with a
historical reference that inherited the same defect.

If the narrow correction is adopted:

1. Apply the one-line change and clarify its scope in the scorer's comments
   and changelog. Preserve the legacy notebook as historical evidence,
   documenting the intentional difference instead of rewriting it silently.
2. Add the hand-calculated cases as permanent scoring tests, particularly a
   case with two observations aged six and seven in a non-grace year. It
   must return 0.5 under the stated rule and fails against current code.
3. Rebuild each affected series in an isolated run. Record the correction
   separately from IGME input refreshes and E6 matching changes. If adopted
   for the new vintage, recompute its full history to avoid introducing a
   false discontinuity only in the latest year. Preserve the old release
   for reproducibility and document any decision about historical restatement.
4. Enumerate the precise intentional old-vintage exception cells, including
   propagated dimension, pillar, overall, and export changes. Verify their
   expected old/new values; retain strict comparisons for all other cells.
   Do not exclude the whole child-mortality column from replication checks.
5. Regenerate rankings, quantiles, aggregates, databank exports, revision
   evidence, and narratives from the same corrected candidate output set.
   Complete the existing source and release review process before promotion.

No full collection/release pipeline was run for this evaluation. The audit
does exercise the scorer, actual legacy scoring loop, and actual index
builder offline. The index builder emits an existing dplyr deprecation
warning about `across()` arguments; it does not affect these results.

## Reproducing the evaluation

The executable audit is
[`2026-10-28-child-mortality-audit/audit.R`](2026-10-28-child-mortality-audit/audit.R).
Run it from the repository root with the existing project R dependencies:

```sh
mkdir -p replication/.scratch
TMPDIR="$PWD/replication/.scratch" \
TMP="$PWD/replication/.scratch" \
TEMP="$PWD/replication/.scratch" \
Rscript --vanilla .cg-docs/brainstorms/2026-10-28-child-mortality-audit/audit.R
```

`--vanilla` avoids automatic renv activation; the script explicitly uses the
existing project library. No dependencies are downloaded. It produces
isolated baseline/proposal CSVs and diagnostic evidence in
[`replication/spi-rep/child-mortality-audit-20261028/`](../../replication/spi-rep/child-mortality-audit-20261028/).
That output directory follows the repository's ignored local-run convention
and is not present in a fresh clone. The script and this report retain the
reproducible method and the main results.

The output includes affected country-year keys, observation counts,
latest-year supporting source rows, policy sensitivity, synthetic cases,
legacy agreement, E6 verification, index effects, rank effects, input/code
SHA-256 hashes, package versions, and the invoked command. These are
evaluation artifacts; they do not record adoption or approval of a release.
