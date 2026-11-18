library(testthat)

source(file.path(here::here("R"), "whats_new.R"))

repo_root <- here::here()
metadata_path <- file.path(
  repo_root,
  "docs/revisions/202611/whats-new-inputs.json"
)

test_that("the pinned preliminary inputs validate", {
  inputs <- whats_new_load_inputs(
    repo_root = repo_root,
    current_dir = "replication/spi-rep/preview-p0p1",
    evidence_dir = "replication/spi-rep/preview-p0p1",
    reference_year = 2025L,
    previous_year = 2024L
  )
  metadata <- whats_new_validate_inventory(metadata_path, repo_root, inputs)

  expect_identical(metadata$release_id, "202611")
  expect_identical(as.integer(metadata$reference_year), 2025L)
  expect_identical(metadata$status, "preliminary")
  expect_equal(nrow(inputs$current_index), 4774L)
  expect_equal(nrow(inputs$previous_index), 4557L)
})

test_that("historical revision summaries preserve status and totals", {
  inputs <- whats_new_load_inputs(
    repo_root = repo_root,
    current_dir = "replication/spi-rep/preview-p0p1",
    evidence_dir = "replication/spi-rep/preview-p0p1"
  )
  summary <- whats_new_revision_dimension_summary(inputs$vintage_diff)

  expect_equal(sum(as.numeric(summary$cells)), 1114)
  expect_equal(
    sum(as.numeric(summary$cells[summary$policy == "refresh"])),
    1073
  )
  expect_equal(
    sum(as.numeric(summary$cells[summary$policy == "frozen"])),
    41
  )
  expect_true(any(summary$status == "pending approval"))
})

test_that("2024 index revision summary distinguishes scores from ranks", {
  inputs <- whats_new_load_inputs(
    repo_root = repo_root,
    current_dir = "replication/spi-rep/preview-p0p1",
    evidence_dir = "replication/spi-rep/preview-p0p1"
  )
  summary <- whats_new_index_summary(inputs$revision_index, year = 2024L)
  overall <- summary[summary$measure == "SPI.INDEX", , drop = FALSE]

  expect_equal(overall$comparable, 188)
  expect_equal(overall$revised, 98)
  expect_equal(overall$added, 0)
  expect_equal(overall$dropped, 0)
  expect_equal(overall$mean_abs_change, 0.94718, tolerance = 1e-4)
  expect_equal(overall$max_abs_change, 8, tolerance = 1e-8)
  expect_gt(overall$rank_moved, overall$revised)
})

test_that("annual results use one current vintage and matched economies", {
  inputs <- whats_new_load_inputs(
    repo_root = repo_root,
    current_dir = "replication/spi-rep/preview-p0p1",
    evidence_dir = "replication/spi-rep/preview-p0p1"
  )
  summary <- whats_new_annual_summary(
    inputs$current_index,
    previous_year = 2024L,
    reference_year = 2025L
  )
  overall <- summary[summary$measure == "SPI.INDEX", , drop = FALSE]

  expect_equal(overall$comparable, 188)
  expect_true(all(summary$comparable > 0))
  expect_true(all(is.finite(summary$previous_mean)))
  expect_true(all(is.finite(summary$current_mean)))
})

test_that("indicator dimensions map to the documented SPI dimensions", {
  indicators <- c(
    "SPI.D1.5.POV",
    "SPI.D2.1.GDDS",
    "SPI.D2.4.NADA",
    "SPI.D3.1.POV",
    "SPI.D4.1.8.BZSVY",
    "SPI.D4.2.3.CRVS",
    "SPI.D5.2.10.GSBP"
  )
  expect_identical(
    whats_new_dimension_from_indicator(indicators),
    c("D1.5", "D2.1", "D2.4", "D3", "D4.1", "D4.2", "D5")
  )
})

test_that("matched annual means do not mix coverage changes with score changes", {
  fixture <- data.frame(
    iso3c = c("AAA", "AAA", "BBB", "CCC"),
    date = c(2024L, 2025L, 2024L, 2025L),
    SPI.INDEX = c(50, 60, 10, 100)
  )
  for (measure in paste0("SPI.INDEX.PIL", 1:5)) {
    fixture[[measure]] <- fixture$SPI.INDEX
  }
  result <- whats_new_annual_summary(fixture)
  expect_equal(result$comparable, rep(1L, 6L))
  expect_equal(result$previous_mean, rep(50, 6L))
  expect_equal(result$current_mean, rep(60, 6L))
  expect_equal(result$change, rep(10, 6L))
})

test_that("balanced trends retain only economies observed in every year", {
  fixture <- data.frame(
    iso3c = c("AAA", "AAA", "BBB"), date = c(2024L, 2025L, 2025L),
    SPI.INDEX = c(50, 60, 100)
  )
  result <- whats_new_balanced_trend(fixture, years = 2024:2025)
  expect_equal(result$economies, c(1L, 1L))
  expect_equal(result$mean_score, c(50, 60))
})

test_that("the report rejects a different output set under the preview inventory", {
  inputs <- whats_new_load_inputs(
    repo_root, "replication/spi-rep/preview-p0p1",
    "replication/spi-rep/preview-p0p1"
  )
  inputs$paths$current_index <- "03_output_data/SPI_index.csv"
  expect_error(
    whats_new_validate_inventory(metadata_path, repo_root, inputs),
    "Inventory does not cover selected input", class = "spi_whats_new_error"
  )
})
