library(testthat)

source(test_path("../../R/cpiby_imf.R"))

test_that("CPIBY joins by IMF code when country names differ", {
  cpi_reference <- data.frame(
    IMF_code = "916",
    IMF_country = "Kazakhstan, Rep. of",
    Common.Reference.Period = "2023M12",
    stringsAsFactors = FALSE
  )
  coicop_weights <- data.frame(
    IMF_code = "916",
    IMF_country = "Kazakhstan, Republic of",
    iso3c = "KAZ",
    last_change = "2018M7",
    stringsAsFactors = FALSE
  )

  joined <- cpiby_imf_join_sources(cpi_reference, coicop_weights)

  expect_equal(joined$iso3c, "KAZ")
  expect_equal(joined$last_change, "2018M7")
  audit <- attr(joined, "cpiby_country_name_audit")
  expect_equal(audit$code_matches, 1L)
  expect_equal(nrow(audit$code_name_mismatches), 1L)
  expect_equal(nrow(audit$name_only), 0L)
})

test_that("country-name audit catches matches missed by IMF-code join", {
  cpi_reference <- data.frame(
    IMF_code = c(NA, "916"),
    IMF_country = c("Country with no code", "Kazakhstan, Rep. of"),
    stringsAsFactors = FALSE
  )
  coicop_weights <- data.frame(
    IMF_code = c("917", "916"),
    IMF_country = c("Country with no code", "Kazakhstan, Republic of"),
    iso3c = c("AAA", "KAZ"),
    last_change = c("2020M1", "2018M7"),
    stringsAsFactors = FALSE
  )

  audit <- cpiby_imf_country_name_audit(cpi_reference, coicop_weights)

  expect_equal(nrow(audit$name_only), 1L)
  expect_equal(audit$name_only$IMF_country, "Country with no code")
  expect_equal(audit$name_only$matched_IMF_code, "917")
})

test_that("duplicate IMF codes fail before the CPIBY join", {
  cpi_reference <- data.frame(
    IMF_code = "916",
    IMF_country = "Kazakhstan, Rep. of",
    stringsAsFactors = FALSE
  )
  coicop_weights <- data.frame(
    IMF_code = c("916", "916"),
    IMF_country = c("Kazakhstan, Republic of", "Kazakhstan"),
    iso3c = c("KAZ", "KAZ"),
    last_change = c("2018M7", "2018M7"),
    stringsAsFactors = FALSE
  )

  expect_error(
    cpiby_imf_join_sources(cpi_reference, coicop_weights),
    "duplicate IMF codes"
  )
})

test_that("the selected IMF workbook exposes name and code audit findings", {
  skip_if_not_installed("readxl")
  workbook <- test_path(
    "../../01_raw_data/5.2_DISM/2026.10_Compiled Data for World Bank - Sep 2026 - Final.xlsx"
  )
  skip_if_not(file.exists(workbook))

  coicop_weights <- tibble::as_tibble(readxl::read_excel(
    workbook,
    sheet = "3. COICOP Month_Last Change",
    skip = 3
  ), .name_repair = "universal")
  names(coicop_weights)[names(coicop_weights) == "Code"] <- "IMF_code"
  names(coicop_weights)[names(coicop_weights) == "Country"] <- "IMF_country"
  names(coicop_weights)[
    names(coicop_weights) == "As.of.September.2026"
  ] <- "last_change"

  cpi_reference <- tibble::as_tibble(readxl::read_excel(
    workbook,
    sheet = "2. CPI Reference Period",
    skip = 2
  ), .name_repair = "universal")
  names(cpi_reference)[names(cpi_reference) == "code"] <- "IMF_code"
  names(cpi_reference)[names(cpi_reference) == "Country"] <- "IMF_country"
  names(cpi_reference)[names(cpi_reference) == "...3"] <-
    "Common.Reference.Period"

  coicop_weights$iso3c <- NA_character_
  audit <- cpiby_imf_country_name_audit(
    cpi_reference,
    coicop_weights
  )

  expect_equal(nrow(audit$name_only), 1L)
  expect_equal(audit$name_only$IMF_country, "British Virgin Islands")
  expect_true(any(audit$code_name_mismatches$IMF_code == "916"))
})
