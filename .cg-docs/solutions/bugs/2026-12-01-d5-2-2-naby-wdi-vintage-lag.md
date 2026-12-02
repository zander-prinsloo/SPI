---
date: 2026-12-01
title: "D5.2.2.NABY uses the WDI vintage year as the SPI reference year"
category: "bugs"
language: "R"
tags: [D5.2.2.NABY, WDI, vintage, reference-year, comparability]
root-cause: "The Rmd pipeline labels WDI metadata by file/vintage year, so the latest WDI release is outside the current SPI year grid and D5.2.2 uses the preceding WDI vintage instead."
severity: "P2"
---

# D5.2.2.NABY uses the WDI vintage year as the SPI reference year

## Decision status

No code or data change is approved at this time. This finding and the possible remedies should be tabled to the SPI Working Group because changing the current-year assignment would create a break in comparability. The current data should remain unchanged pending that decision.

## Problem

India's national accounts base year in the latest WDI metadata is `2022/23`, but the 202611 SPI draft reports `2011/12` for D5.2.2.NABY. The current draft therefore scores India at `0` rather than `0.5` for the current reference year.

The former Rmd pipeline also exhibits this behavior. Its metadata grid ends at `end_date`, while it reads WDI metadata through `end_date + 1`. Each WDI file is assigned the year in its filename as `date`. The D5.2.2 raw file is then generated from that table and joined back to the SPI grid.

Evidence:

- The output grid is constructed only through `end_date` in [01-SPI_data_prep.Rmd](../../../02_programs/01-SPI_data_prep.Rmd#L50).
- WDI files are loaded through `end_date + 1` and labelled with the file year in [01-SPI_data_prep.Rmd](../../../02_programs/01-SPI_data_prep.Rmd#L1285).
- D5.2.2 writes and then reads the materialized raw file in [01-SPI_data_prep.Rmd](../../../02_programs/01-SPI_data_prep.Rmd#L3888).
- The current India row in [D5.2.2.NABY_raw_metadata.csv](../../../01_raw_data/5.2_DISM/D5.2.2.NABY_raw_metadata.csv#L899) is `2011/12` for date 2025.

For the 202611 release, WDI 2026 is treated as date 2026, while the SPI grid ends at 2025. Consequently, the 2026 WDI revision is not used for the 2025 SPI row. In the next annual update, when the grid extends through 2026, the WDI 2026 row would enter the output and India would show `2022/23` with a score of `0.5`, assuming the WDI file is included and the Rmd is rerun.

## Root Cause

The pipeline conflates two different concepts:

1. WDI release/vintage year: the year in `WDI_metadata_2026.csv`.
2. SPI reference year: the year represented by the SPI output row.

The former pipeline uses the first value as the second. The result is a systematic one-year lag when a new WDI release revises a current-year metadata value. The WDI file list is also hard-coded, so new files are not discovered automatically.

This is not an India-specific problem. Any country whose NABY value changes in a new WDI release can be affected.

## Options for Working Group consideration

### Option 1: Keep the current behavior

Allow the WDI revision to appear in the following year's SPI row. This preserves the existing time-series construction and avoids an immediate comparability break, but accepts a one-year lag.

### Option 2: Remap the latest WDI release to the current SPI reference year

For D5.2.2 only, treat `WDI_metadata_(end_date + 1)` as the source for SPI year `end_date`. Under this approach, India's `2022/23` value would be applied to 2025 in the 202611 draft and score `0.5`.

This is the preferred technical design if the Working Group decides that the latest WDI release is a correction to the current SPI reference year. It should not change the global WDI date logic used by other indicators.

### Option 3: Broaden the vintage/reference-year model

Represent source vintage and SPI reference year as separate fields throughout the pipeline. This is the most conceptually robust design, but it is broader than the immediate NABY issue and would require a wider comparability review.

## Proposed implementation if approved

Implement Option 2 narrowly for D5.2.2:

- select the latest WDI release explicitly;
- map its current-release rows to `end_date` for the D5.2.2 output;
- retain historical rows unchanged;
- keep `source_vintage` separate from `date`;
- enforce one row per `(iso3c, date)` and fail visibly on missing or duplicate current-year source rows;
- add tests showing that India changes from `2011/12`, score `0`, to `2022/23`, score `0.5`, only when the option is enabled;
- compare all affected countries before release to identify the full comparability impact.

Until the Working Group decides, no implementation or data correction should be made.

## Prevention

- Do not infer an observation year from a source filename without documenting the mapping.
- Keep source vintage and reference year as separate concepts in raw and derived data.
- Add a regression test for the current-year WDI release and the expected output year.
- Require an explicit Working Group decision before reassigning revised source values to an already published SPI year.
