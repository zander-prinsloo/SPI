---
date: 2026-12-03
title: "D5.2.10 GSBP duplicates 2021 country-year keys"
category: "bugs"
type: "bug"
language: "R"
tags: [GSBP, D5.2.10, duplicate-keys, WDI, historical-fallback, comparability]
root-cause: "The shared yearly reader copied 2022 into 2021 even when a dedicated 2021 file existed."
severity: "P1"
test-written: "yes"
fix-confirmed: "yes"
red-phase-confirmed: "yes"
expected-behavior-source: "user-requirement"
test-gap: "edge-case-gap"
---

# D5.2.10 GSBP duplicates 2021 country-year keys

## Symptom

Estimation stopped before writing outputs. The [latest WDI join](../../../R/wdi_latest_raw.R#L228) rejected 190 duplicate 2021 GSBP country-year keys.

## Expected behavior source

User requirement: use the dedicated 2021 file when it exists. Reuse 2022 for 2021 only when the 2021 file is absent. Keep the WDI uniqueness check.

## Root cause

The shared yearly reader loaded the dedicated 2021 GSBP file, then copied all 2022 rows into 2021. Both files supplied the same countries and GSBP values, so the join received two identical copies of each affected row. Commit `9e0d4c4` added the uniqueness check before the CSV writer, which had previously been able to drop exact duplicates.

## Reproduction test

The [GSBP regression test](../../../tests/testthat/test-scoring.R#L534) gives the same country `No` in 2021 and `Yes` in 2022. It first checks that the reader uses the 2022 value for both years when the 2021 file is absent. It then adds the dedicated 2021 file and checks that 2021 retains its own raw value and score, 2022 stays unchanged, and the keys are unique. Before the fix, the two assertions for the dedicated-file case failed. Both scenarios pass after the fix.

## Test gap

`edge-case-gap`: The earlier tests checked binary scoring and 2024 parity, but none used both annual files together. The new fixture uses different values so it detects the wrong source even if the row count looks right.

## Fix

The [shared reader](../../../R/dim5.R#L83) checks for the 2021 file for each indicator before adding the fallback. The WDI check, indicator scoring, and index weights are unchanged.

```r
if (y == 2022 && !file.exists(file_2021)) {
  yearly[[length(yearly) + 1]] <- file_y %>% dplyr::mutate(date = 2021)
}
```

### Comparability check

The fix removed 190 duplicate rows and preserved every distinct row returned by the GSBP, EMPL, and FINA scorers. After the existing post-processing, the raw values, scores, and coverage of all three indicators matched the [approved 2004–2024 SPI data](../../../03_output_data/SPI_data.csv) on all 4,557 country-year keys. This isolates the effect of the fix. It is not a full pipeline rerun or release sign-off.

## Lessons learned

- Test both the presence and absence of an authoritative file whenever a fallback is allowed. Use distinct values so the test checks source precedence as well as key uniqueness.
- Do not infer separate observations from separate filenames. The 2021 and 2022 GSBP files already had identical values for the same 190 economies when first committed.
- The [legacy GSBP recipe](../../../02_programs/01-SPI_data_prep.Rmd#L4739) reads each year separately. The shared reader still permits a GSBP backfill if the 2021 file is missing, but that recipe does not specify it. For release runs, require the archived file or disclose the substitution and obtain approval. The legacy EMPL and FINA recipes do use 2022 for 2021.

## Related

None.
