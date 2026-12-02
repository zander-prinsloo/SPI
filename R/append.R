# =============================================================================
# Append and save logic
# =============================================================================
# Ported from the "append" and "save" chunks of 01-SPI_data_prep.Rmd.
#
# This is the FINAL assembly step of the data prep pipeline. It:
#   1. Selects SPI/RAW columns from all dimensions and joins them onto the
#      full country grid.
#   2. Adds the collected World Bank population snapshot.
#   3. Carries forward missing SPI values within each country (na.locf).
#   4. Applies the OECD high-income adjustment (sets several indicators to
#      1 for high-income OECD countries).
#   5. Writes SPI_data.csv/.dta to the candidate directory. Validation and
#      complete-set promotion to 03_output_data/ are orchestrated separately.
#
# Created: 2026-09-21
# =============================================================================

# The pipe operator (%>%) comes from magrittr (loaded via tidyverse in the
# original Rmds). We import it explicitly so this file is self-contained.
`%>%` <- magrittr::`%>%`

# dplyr functions (if_else, case_when, etc.) are used unqualified throughout
# this file, matching the tidyverse style of the original Rmds.
library(dplyr)

# =============================================================================
# OECD country list
# =============================================================================

#' Get the list of OECD countries (as iso3c codes)
#'
#' The original pipeline fetches this from the World Bank API
#' (region=OED) at runtime and matches by country NAME. Matching by name is
#' fragile: the World Bank API renames countries over time (e.g. NRU was
#' renamed "Nauru" -> "Naoero"), which would silently drop countries from
#' the adjustment. We match by iso3c code instead (the API's `id` field),
#' which is stable across renames.
#'
#' To keep estimation based on recorded inputs, read the collection snapshot.
#' Acquisition/cache updates belong to
#' R/collect_world_bank.R and the collection graph.
#'
#' @param params List of pipeline parameters.
#' @return A character vector of OECD iso3c codes (plus "SGP" for
#'   Singapore, which participates in OECD standards but is not a member).
#' @export
get_oecd_countries <- function(params) {
  artifact_path <- file.path(
    params$collection_dir,
    "world_bank",
    "oecd_countries.rds"
  )
  if (!file.exists(artifact_path)) {
    stop(
      "WORLD BANK OECD COLLECTION ARTIFACT NOT FOUND: ", artifact_path,
      "\nRun the data collection pipeline before estimation.",
      call. = FALSE
    )
  }
  readRDS(artifact_path)
}

# =============================================================================
# Population data
# =============================================================================

#' Read the collected World Bank population snapshot
#'
#' Supplies the "append" chunk's SP.POP.TOTL values for 2004:end_date.
#' The collection graph acquires the data; this reader performs no API request.
#'
#' The result is read from the collected population snapshot so
#' repeated runs within a vintage use the same population snapshot (P2.2).
#' The configured snapshot filename depends on end_date.
#'
#' @param params List of pipeline parameters.
#' @return A tibble with iso3c, date, population.
#' @export
get_population <- function(params) {
  artifact_path <- file.path(
    params$collection_dir,
    "world_bank",
    sprintf("population_%d.rds", params$end_date)
  )
  if (!file.exists(artifact_path)) {
    stop(
      "WORLD BANK POPULATION COLLECTION ARTIFACT NOT FOUND: ", artifact_path,
      "\nRun the data collection pipeline before estimation.",
      call. = FALSE
    )
  }
  readRDS(artifact_path)
}

# =============================================================================
# Append
# =============================================================================

#' Append all dimensions and apply final adjustments
#'
#' Mirrors the "append" chunk. Joins all dimension outputs onto the grid,
#' adds population, carries forward SPI values, and applies the OECD
#' high-income adjustment.
#'
#' @param dims  A list of dimension tibbles (dim1_5, dim2, dim3, dim4, dim5).
#' @param params List of pipeline parameters.
#' @param grid   The country x year grid.
#' @param latest_wdi_raw Latest WDI raw fields for the current SPI row.
#' @return The final SPI data frame (SPI + RAW columns + metadata + population).
#' @export
append_spi <- function(dims, params, grid, latest_wdi_raw) {
  # --- Combine all dimensions ------------------------------------------------
  spi_df <- grid
  for (dim in dims) {
    spi_df <- spi_df %>%
      dplyr::left_join(dim, by = c("iso3c", "date"))
  }

  # --- Add population --------------------------------------------------------
  pop_df <- get_population(params)

  # Create final dataset
  spi_df_final <- spi_df %>%
    dplyr::select(iso3c, date, dplyr::starts_with("SPI"), dplyr::starts_with("RAW")) %>%
    dplyr::right_join(grid, by = c("iso3c", "date")) %>%
    dplyr::left_join(pop_df, by = c("iso3c", "date")) %>%
    dplyr::arrange(-date, iso3c)

  # --- OECD high-income adjustment -------------------------------------------
  # Match by iso3c (not country name) so the adjustment is robust to World
  # Bank API country renames (e.g. NRU "Nauru" -> "Naoero"). See
  # get_oecd_countries().
  #
  # NOTE (P2.4): the income_level column comes from params$country_metadata
  # (the collected snapshot loaded by load_params()). This mirrors the
  # original Rmd, which also used the live wb_countries() income levels.
  # The snapshot is consistent within a run; income reclassifications
  # between vintages are documented WB API drift.
  country_mod_list <- get_oecd_countries(params)

  spi_df_final <- spi_df_final %>%
    dplyr::arrange(country, date) %>%
    dplyr::group_by(iso3c) %>%
    dplyr::mutate(dplyr::across(
      dplyr::starts_with("SPI"),
      zoo::na.locf,
      na.rm = FALSE
    )) %>%
    dplyr::mutate(dplyr::across(
      c(
        "SPI.D2.1.GDDS",
        "SPI.D5.1.DILG",
        "SPI.D5.2.3.CNIN",
        "SPI.D5.2.5.HOUS",
        "SPI.D5.2.6.EMPL",
        "SPI.D5.2.8.FINA",
        "SPI.D5.2.10.GSBP",
        "SPI.D5.5.DIFI"
      ),
      ~ dplyr::if_else(
        (income_level == "High income") & (iso3c %in% country_mod_list),
        1,
        .
      )
    )) %>%
    dplyr::ungroup()

  append_latest_wdi_raw(spi_df_final, latest_wdi_raw)
}

# =============================================================================
# Save
# =============================================================================

#' Save the final SPI data to CSV and Stata
#'
#' Mirrors the "save" chunk. Writes SPI_data.csv and SPI_data.dta to the
#' candidate directory; validation and promotion are separate targets.
#'
#' @param spi_df_final The final SPI data frame from append_spi().
#' @param params       List of pipeline parameters.
#' @return A list with the paths written.
#' @export
save_spi <- function(spi_df_final, params) {
  # --- Write to CSV ----------------------------------------------------------
  csv_path <- file.path(params$estimation_write_dir, "SPI_data.csv")
  spi_df_final %>%
    dplyr::distinct() %>%
    dplyr::mutate(dplyr::across(is.list, as.character)) %>%
    write_output_csv(csv_path)

  # --- Write to Stata --------------------------------------------------------
  dta_path <- file.path(params$estimation_write_dir, "SPI_data.dta")
  spi_df_final %>%
    dplyr::mutate(dplyr::across(is.list, as.character)) %>%
    dplyr::rename_with(~ gsub(".", "_", .x, fixed = TRUE)) %>%
    dplyr::select(-latitude, -longitude) %>%
    write_output_dta(dta_path)

  list(csv = csv_path, dta = dta_path)
}
