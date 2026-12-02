# =============================================================================
# Latest WDI metadata for SPI-data transparency fields
# =============================================================================
# This module deliberately separates the latest WDI release/vintage from the
# SPI reference year. It adds informational RAW columns only; it does not
# participate in scoring.
# =============================================================================

WDI_LATEST_RAW_FIELDS <- c(
  External.debt.Reporting.status =
    "RAW.D1.5.DT.TDS.DPPF.XP.ZS.WDI_LATEST",
  IMF.data.dissemination.standard =
    "RAW.D2.1.GDDS.WDI_LATEST",
  Vital.registration.complete =
    "RAW.D4.2.3.CRVS.WDI_LATEST",
  System.of.National.Accounts =
    "RAW.D5.2.1.SNAU.WDI_LATEST",
  National.accounts.base.year =
    "RAW.D5.2.2.NABY.WDI_LATEST"
)

#' Return the latest WDI metadata source path for a pipeline run
#'
#' @param params Pipeline parameters containing raw_dir and end_date.
#' @return A single character path.
#' @export
latest_wdi_metadata_path <- function(params) {
  file.path(
    params$raw_dir,
    "metadata",
    sprintf("WDI_metadata_%d.csv", params$end_date + 1L)
  )
}

#' Transform one WDI metadata release into latest SPI raw fields
#'
#' The source release is assigned to the SPI current reference row, but its
#' release year is not used as the output date. Source cells are converted to
#' character explicitly so values such as 2022/23 are preserved.
#'
#' @param wdi_metadata WDI metadata for one release with universal names.
#' @param end_date SPI output reference year receiving the latest values.
#' @param valid_iso3c Optional vector of valid SPI country codes.
#' @return A tibble with iso3c, date, and five latest WDI raw columns.
#' @export
build_latest_wdi_raw <- function(
    wdi_metadata,
    end_date,
    valid_iso3c = NULL) {
  source_fields <- names(WDI_LATEST_RAW_FIELDS)
  required_fields <- c("Income.Group", source_fields)
  missing_fields <- setdiff(required_fields, names(wdi_metadata))

  if (length(missing_fields) > 0L) {
    rlang::abort(
      paste0(
        "LATEST WDI SCHEMA MISMATCH: missing required WDI field(s): ",
        paste(missing_fields, collapse = ", ")
      )
    )
  }

  code_fields <- intersect(c("Code", "Country.Code"), names(wdi_metadata))
  if (length(code_fields) == 0L) {
    rlang::abort(
      "LATEST WDI SCHEMA MISMATCH: missing country code field (Code or Country.Code)"
    )
  }

  code <- as.character(wdi_metadata[[code_fields[[1L]]]])
  if (length(code_fields) > 1L) {
    fallback_code <- as.character(wdi_metadata[[code_fields[[2L]]]])
    conflicting <- !is.na(code) &
      nzchar(trimws(code)) &
      !is.na(fallback_code) &
      nzchar(trimws(fallback_code)) &
      code != fallback_code
    if (any(conflicting)) {
      rlang::abort(
        "LATEST WDI COUNTRY CODE FIELDS CONFLICT for one or more rows"
      )
    }
    use_fallback <- is.na(code) | !nzchar(trimws(code))
    code[use_fallback] <- fallback_code[use_fallback]
  }

  income_group <- as.character(wdi_metadata[["Income.Group"]])
  country_rows <- !is.na(income_group) &
    nzchar(trimws(income_group))
  code <- code[country_rows]

  if (any(is.na(code) | !nzchar(trimws(code)))) {
    rlang::abort(
      "LATEST WDI COUNTRY CODE MISSING for one or more country rows"
    )
  }

  latest <- tibble::tibble(
    iso3c = code,
    date = as.integer(end_date)
  )

  for (source_field in source_fields) {
    latest[[WDI_LATEST_RAW_FIELDS[[source_field]]]] <-
      as.character(wdi_metadata[[source_field]][country_rows])
  }

  if (!is.null(valid_iso3c)) {
    valid_iso3c <- unique(as.character(valid_iso3c))
    unknown_codes <- setdiff(latest$iso3c, valid_iso3c)
    if (length(unknown_codes) > 0L) {
      rlang::abort(
        paste0(
          "LATEST WDI COUNTRY CODE(S) NOT IN SPI COUNTRY SET: ",
          paste(unknown_codes, collapse = ", ")
        )
      )
    }
    latest <- latest |>
      dplyr::filter(.data$iso3c %in% valid_iso3c)
  }

  duplicate_codes <- unique(latest$iso3c[duplicated(latest$iso3c)])
  if (length(duplicate_codes) > 0L) {
    rlang::abort(
      paste0(
        "LATEST WDI SOURCE HAS DUPLICATE COUNTRY KEY(S): ",
        paste(duplicate_codes, collapse = ", ")
      )
    )
  }

  latest |>
    dplyr::select(
      "iso3c",
      "date",
      dplyr::all_of(unname(WDI_LATEST_RAW_FIELDS))
    ) |>
    dplyr::arrange(.data$iso3c)
}

#' Read and transform the latest WDI metadata release
#'
#' @param params Pipeline parameters containing raw_dir, end_date, and
#'   country_metadata.
#' @param source_file Optional explicit source file path, used by targets and
#'   tests to make the file dependency visible.
#' @return A tibble with latest WDI raw fields for the current SPI row.
#' @export
read_latest_wdi_raw <- function(params, source_file = NULL) {
  if (is.null(source_file)) {
    source_file <- latest_wdi_metadata_path(params)
  }

  if (!file.exists(source_file)) {
    rlang::abort(
      paste0(
        "WDI METADATA NOT FOUND: ",
        source_file,
        "\nDownload the latest WDI metadata and place it at the expected path."
      )
    )
  }

  wdi_metadata <- readr::read_csv(
    source_file,
    col_types = readr::cols(.default = readr::col_character()),
    name_repair = "universal",
    progress = FALSE,
    show_col_types = FALSE
  )

  valid_iso3c <- NULL
  if (!is.null(params$country_metadata) &&
      "iso3c" %in% names(params$country_metadata)) {
    valid_iso3c <- params$country_metadata$iso3c
  }

  build_latest_wdi_raw(
    wdi_metadata = wdi_metadata,
    end_date = params$end_date,
    valid_iso3c = valid_iso3c
  )
}

#' Join latest WDI raw fields onto final SPI data
#'
#' This guard is intentionally separate from source transformation so it can
#' test that the final additive join preserves all existing rows and columns.
#'
#' @param spi_data Final SPI data before latest-WDI transparency fields.
#' @param latest_wdi_raw Output from build_latest_wdi_raw().
#' @return spi_data with five additive latest-WDI raw columns.
#' @export
append_latest_wdi_raw <- function(spi_data, latest_wdi_raw) {
  key_columns <- c("iso3c", "date")
  latest_columns <- unname(WDI_LATEST_RAW_FIELDS)
  required_latest <- c(key_columns, latest_columns)
  missing_latest <- setdiff(required_latest, names(latest_wdi_raw))

  if (length(missing_latest) > 0L) {
    rlang::abort(
      paste0(
        "LATEST WDI JOIN TABLE MISSING COLUMN(S): ",
        paste(missing_latest, collapse = ", ")
      )
    )
  }

  if (!all(key_columns %in% names(spi_data))) {
    rlang::abort("SPI DATA IS MISSING iso3c/date JOIN KEYS")
  }

  existing_latest <- intersect(latest_columns, names(spi_data))
  if (length(existing_latest) > 0L) {
    rlang::abort(
      paste0(
        "SPI DATA ALREADY CONTAINS LATEST WDI COLUMN(S): ",
        paste(existing_latest, collapse = ", ")
      )
    )
  }

  if (anyDuplicated(latest_wdi_raw[key_columns]) > 0L) {
    rlang::abort("LATEST WDI JOIN TABLE HAS DUPLICATE iso3c/date KEYS")
  }

  if (anyDuplicated(spi_data[key_columns]) > 0L) {
    rlang::abort("SPI DATA HAS DUPLICATE iso3c/date KEYS BEFORE LATEST WDI JOIN")
  }

  before_keys <- spi_data |>
    dplyr::select(dplyr::all_of(key_columns))
  joined <- spi_data |>
    dplyr::left_join(
      latest_wdi_raw,
      by = key_columns
    )
  after_keys <- joined |>
    dplyr::select(dplyr::all_of(key_columns))

  if (nrow(joined) != nrow(spi_data) ||
      !identical(before_keys, after_keys)) {
    rlang::abort(
      "LATEST WDI JOIN CHANGED SPI DATA ROW COUNT OR JOIN KEYS"
    )
  }

  joined
}
