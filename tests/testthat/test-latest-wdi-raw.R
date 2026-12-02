# =============================================================================
# Tests for latest WDI transparency fields
# =============================================================================

library(testthat)

source(file.path(here::here("R"), "wdi_latest_raw.R"))

latest_wdi_fixture <- function() {
  tibble::tibble(
    Country.Code = c("IND", "AAA", "REG"),
    Income.Group = c("Lower middle income", "High income", NA_character_),
    External.debt.Reporting.status = c("Actual", "Estimate", "Actual"),
    IMF.data.dissemination.standard = c(
      "Special Data Dissemination Standard (SDDS)",
      "Enhanced General Data Dissemination System (e-GDDS)",
      "Special Data Dissemination Standard (SDDS)"
    ),
    Vital.registration.complete = c("Yes", "No", "Yes"),
    System.of.National.Accounts = c(
      "Country uses the 2008 System of National Accounts methodology",
      "Country uses the 1993 System of National Accounts methodology",
      "Country uses the 2008 System of National Accounts methodology"
    ),
    National.accounts.base.year = c("2022/23", "2018", "2020")
  )
}

latest_wdi_params <- function(raw_dir, end_date = 2025) {
  list(
    raw_dir = raw_dir,
    end_date = end_date,
    country_metadata = tibble::tibble(iso3c = c("IND", "AAA"))
  )
}

test_that("latest WDI helper maps all five fields to the current SPI date", {
  result <- build_latest_wdi_raw(
    latest_wdi_fixture(),
    end_date = 2025,
    valid_iso3c = c("IND", "AAA")
  )

  expect_named(
    result,
    c(
      "iso3c",
      "date",
      "RAW.D1.5.DT.TDS.DPPF.XP.ZS.WDI_LATEST",
      "RAW.D2.1.GDDS.WDI_LATEST",
      "RAW.D4.2.3.CRVS.WDI_LATEST",
      "RAW.D5.2.1.SNAU.WDI_LATEST",
      "RAW.D5.2.2.NABY.WDI_LATEST"
    )
  )
  expect_equal(nrow(result), 2L)
  expect_equal(unique(result$date), 2025)
  expect_equal(
    result$RAW.D5.2.2.NABY.WDI_LATEST[result$iso3c == "IND"],
    "2022/23"
  )
  expect_type(result$RAW.D5.2.2.NABY.WDI_LATEST, "character")
  expect_equal(
    result$RAW.D1.5.DT.TDS.DPPF.XP.ZS.WDI_LATEST[result$iso3c == "AAA"],
    "Estimate"
  )
})
test_that("latest WDI reader uses the end-date-plus-one source file", {
  raw_dir <- withr::local_tempdir()
  dir.create(file.path(raw_dir, "metadata"))
  path <- file.path(raw_dir, "metadata", "WDI_metadata_2026.csv")
  readr::write_csv(latest_wdi_fixture(), path)

  result <- read_latest_wdi_raw(latest_wdi_params(raw_dir))

  expect_setequal(result$iso3c, c("IND", "AAA"))
  expect_equal(unique(result$date), 2025)
  expect_equal(
    result$RAW.D5.2.2.NABY.WDI_LATEST[result$iso3c == "IND"],
    "2022/23"
  )
})

test_that("latest WDI join populates only the current-year rows", {
  spi_data <- tibble::tibble(
    iso3c = c("IND", "IND", "AAA", "AAA"),
    date = c(2024, 2025, 2024, 2025),
    SPI.D5.2.2.NABY = c(0, 0, 1, 1),
    RAW.D5.2.2.NABY = c("2011/12", "2011/12", "2018", "2018")
  )
  latest <- build_latest_wdi_raw(
    latest_wdi_fixture(),
    end_date = 2025,
    valid_iso3c = c("IND", "AAA")
  )

  result <- append_latest_wdi_raw(spi_data, latest)

  expect_equal(nrow(result), nrow(spi_data))
  expect_equal(result[c("iso3c", "date")], spi_data[c("iso3c", "date")])
  expect_true(all(is.na(
    result$RAW.D5.2.2.NABY.WDI_LATEST[result$date < 2025]
  )))
  expect_equal(
    result$RAW.D5.2.2.NABY.WDI_LATEST[
      result$iso3c == "IND" & result$date == 2025
    ],
    "2022/23"
  )
  expect_equal(result$RAW.D5.2.2.NABY[result$iso3c == "IND"], c("2011/12", "2011/12"))
  expect_equal(result$SPI.D5.2.2.NABY[result$iso3c == "IND"], c(0, 0))
})

test_that("latest WDI helper excludes aggregates and preserves missing values", {
  fixture <- latest_wdi_fixture()
  fixture$National.accounts.base.year[fixture$Country.Code == "AAA"] <- NA_character_

  result <- build_latest_wdi_raw(
    fixture,
    end_date = 2025,
    valid_iso3c = c("IND", "AAA")
  )

  expect_false("REG" %in% result$iso3c)
  expect_true(is.na(
    result$RAW.D5.2.2.NABY.WDI_LATEST[result$iso3c == "AAA"]
  ))
})

test_that("latest WDI helper rejects missing required fields", {
  fixture <- latest_wdi_fixture()
  fixture$National.accounts.base.year <- NULL

  expect_error(
    build_latest_wdi_raw(fixture, end_date = 2025),
    "required WDI field"
  )
})

test_that("latest WDI helper rejects duplicate country keys", {
  fixture <- dplyr::bind_rows(latest_wdi_fixture()[1, ], latest_wdi_fixture()[1, ])

  expect_error(
    build_latest_wdi_raw(fixture, end_date = 2025, valid_iso3c = "IND"),
    "(?i)duplicate"
  )
})

test_that("latest WDI reader rejects a missing source file", {
  raw_dir <- withr::local_tempdir()

  expect_error(
    read_latest_wdi_raw(latest_wdi_params(raw_dir)),
    "WDI METADATA NOT FOUND"
  )
})

test_that("targets declares the latest WDI dependency and final join", {
  targets_text <- paste(
    readLines(here::here("_targets.R"), warn = FALSE),
    collapse = "\n"
  )

  expect_match(targets_text, 'name = "latest_wdi_file"')
  expect_match(targets_text, 'name = "latest_wdi_raw"')
  expect_match(
    targets_text,
    "append_spi\\(dims, params, country_grid, latest_wdi_raw\\)"
  )
})

test_that("latest WDI columns are not selected as index indicators", {
  latest <- build_latest_wdi_raw(
    latest_wdi_fixture(),
    end_date = 2025,
    valid_iso3c = c("IND", "AAA")
  )
  spi_data <- append_latest_wdi_raw(
    tibble::tibble(
      iso3c = c("IND", "AAA"),
      date = c(2025, 2025),
      SPI.D5.2.2.NABY = c(0, 1)
    ),
    latest
  )
  index_fields <- spi_data |>
    dplyr::select(dplyr::starts_with("SPI")) |>
    names()

  expect_false(any(grepl("WDI_LATEST", index_fields, fixed = TRUE)))
})
