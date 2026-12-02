---
date: 2026-12-01
title: "D5.2.4 CPIBY IMF sheets were joined by country name"
category: "bugs"
type: "bug"
language: "R"
tags: [D5.2.4.CPIBY, IMF, country-code, country-name, merge, scoring]
root-cause: "The CPI reference-period sheet was joined to the COICOP weights sheet by display country name instead of IMF country code."
severity: "P1"
test-written: "yes"
fix-confirmed: "yes"
expected-behavior-source: "user requirement"
test-gap: "none"
---

# D5.2.4 CPIBY IMF sheets were joined by country name

## Symptom

For Kazakhstan in the 202611 draft, the IMF source data support a 0.5
D5.2.4.CPIBY score based on the 2023 reference period, but the output was 0.
The COICOP weights sheet identifies the country as `Kazakhstan, Republic of`,
while the CPI reference-period sheet identifies it as `Kazakhstan, Rep. of`.
The name-based join therefore failed, leaving the IMF raw value unavailable
and allowing the prior zero to be carried forward.

## Root cause

The current and historical IMF CPIBY source sheets were linked using the
display country name. Those names are not stable identifiers across IMF
worksheets. The source also exposes a numeric IMF country code in both sheets,
which is the appropriate cross-sheet key.

## Fix

The targets pipeline now normalizes IMF codes and joins the CPI reference
period to the COICOP weights by that code for both the current and historical
IMF workbooks. The scoring rules and year-selection logic are unchanged.

The join also retains an audit of country names. It reports code/name
discrepancies and identifies name-only matches that were not eligible for the
code join. Duplicate nonmissing IMF codes fail loudly rather than producing an
ambiguous score.

## Impact

A diagnostic of the current 2026 IMF workbook found approximately 50
code/name discrepancies across the two sheets, including Kazakhstan; 49 have
an SPI country-code mapping. One additional name-only match was found for
British Virgin Islands, where the reference sheet has no IMF code. The
code-based fix restores valid links for countries with matching IMF codes; it
does not assert that every discrepancy changes a published score. The
corrected source values span the CPIBY scores 0, 0.5, and 1. For Kazakhstan,
the 2025 raw IMF reference period is now `2023` and the score is `0.5` rather
than `0`.

The 49 affected SPI economies are: Afghanistan, Armenia, Azerbaijan, Belarus,
Central African Republic, China, Macao, Croatia, Czech Republic, Democratic
Republic of the Congo, Dominican Republic, Egypt, Equatorial Guinea, Eritrea,
Estonia, Ethiopia, Fiji, Hong Kong SAR, Iran, Kazakhstan, Korea, Kosovo,
Kyrgyz Republic, Lao PDR, Latvia, Lithuania, Madagascar, Marshall Islands,
Mauritania, Moldova, Montserrat, Mozambique, Palau, Poland, Republic of Congo,
San Marino, Serbia, Slovak Republic, Slovenia, South Sudan, Syria, São Tomé
and Príncipe, Tajikistan, Timor-Leste, Turkey, Uzbekistan, Venezuela, and
Yemen.

Andorra has a code/name discrepancy but no SPI country-code mapping, so it is
not affected in the SPI output. British Virgin Islands has a name-only match
but no IMF code in the reference sheet and remains flagged for review.

## Verification

- `tests/testthat/test-cpiby-imf.R` verifies code-based joining with different
  Kazakhstan names, duplicate-code protection, and the country-name audit
  against the selected current workbook.
- `tests/testthat/test-scoring.R` verifies the end-to-end Kazakhstan result in
  `score_cpiby()` while preserving the prior-vintage values for earlier years.
- The implementation is in `R/cpiby_imf.R` and `R/dim5.R`; `_targets.R` sources
  `R/` for the new targets pipeline, so the fix applies to the active targets
  execution path.
