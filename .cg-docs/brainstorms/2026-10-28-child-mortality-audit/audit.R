# Run from the repository root using Rscript --vanilla. Production code and
# release files are read only. Evidence is written under replication/.
.libPaths(c(Sys.glob("renv/library/macos/*/*"), .libPaths()))
suppressPackageStartupMessages(library(dplyr))
source("R/setup.R")
source("R/schema.R")
source("R/dim1_5.R")
source("R/index.R")

out_dir <- "replication/spi-rep/child-mortality-audit-20261028"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
write_evidence <- function(data, name) {
  readr::write_csv(data, file.path(out_dir, paste0(name, ".csv")))
}

# Make the exact proposed one-line correction in memory. Require exactly
# one rec_window replacement, exclusively inside the temp_10 assignment.
replacements <- 0L
replace_window <- function(expr) {
  if (identical(expr, quote(rec_window))) {
    replacements <<- replacements + 1L
    return(10)
  }
  if (is.call(expr)) {
    for (i in seq_along(expr)) expr[[i]] <- replace_window(expr[[i]])
  }
  return(expr)
}
patch_long_branch <- function(expr) {
  if (!is.call(expr)) return(expr)
  if (identical(expr[[1]], quote(`<-`)) &&
      identical(expr[[2]], quote(temp_10))) {
    expr[[3]] <- replace_window(expr[[3]])
  } else {
    for (i in seq_along(expr)) expr[[i]] <- patch_long_branch(expr[[i]])
  }
  return(expr)
}
proposed_score <- score_child_mortality
body(proposed_score) <- patch_long_branch(body(proposed_score))
stopifnot(replacements == 1L)

# Independent hand-calculated cases. Older reference years avoid the
# existing 6/7-year grace periods unless a case specifically tests them.
cases <- tibble::tibble(
  case = c(
    "two_recent", "one_only", "two_age_6_7", "age_10_inclusive",
    "age_11_excluded", "one_recent_one_old", "two_future",
    "unknown_dates", "indicator_date_full_credit", "survey_date_with_na",
    "recent_7_full", "recent_8_half", "penultimate_6_full",
    "penultimate_7_half", "age_5_full", "mixed_future_and_old"
  ),
  reference = c(rep(2022, 10), 2024, 2024, 2023, 2023, 2022, 2022),
  date = list(
    c(2020, 2021), 2020, c(2015, 2016), c(2012, 2012),
    c(2011, 2011), c(2020, 2013), c(2023, 2024),
    c(NA_real_, NA_real_), c(2000, 2001), c(2014, 2015),
    c(2017, 2017), c(2016, 2016), c(2017, 2017),
    c(2016, 2016), c(2017, 2017), c(2023, 2013)
  ),
  ind_date = list(
    c(2020, 2021), 2020, c(2015, 2016), c(2012, 2012),
    c(2011, 2011), c(2020, 2013), c(2023, 2024),
    c(NA_real_, NA_real_), c(2020, 2021), c(NA_real_, NA_real_),
    c(2017, 2017), c(2016, 2016), c(2017, 2017),
    c(2016, 2016), c(2017, 2017), c(2023, 2013)
  ),
  expected = c(1, 0, 0.5, 0.5, 0, 0.5, 0, 0, 1, 0.5,
               1, 0.5, 1, 0.5, 1, 0)
)
case_results <- purrr::map_dfr(seq_len(nrow(cases)), function(i) {
  data <- tibble::tibble(
    iso3c = "AAA", date = cases$date[[i]],
    ind_date = cases$ind_date[[i]]
  )
  params <- list(end_date = 2024, span = cases$reference[[i]])
  tibble::tibble(
    case = cases$case[[i]], expected = cases$expected[[i]],
    current = score_child_mortality(data, params)$SPI.D1.5.CHLD.MORT,
    proposed = proposed_score(data, params)$SPI.D1.5.CHLD.MORT
  )
})
write_evidence(case_results, "synthetic_cases")
stopifnot(all(case_results$proposed == case_results$expected))
stopifnot(any(case_results$current != case_results$expected))

# A separate implementation records actual counts and alternative policies.
# This is also an independent cross-check of the in-memory minimal patch.
count_scores <- function(data, params) {
  purrr::map_dfr(params$span, function(year) {
    grace <- max(0, year - (params$end_date - 2))
    in_window <- function(x, width) !is.na(x) & x <= year & x >= year - width
    data |>
      mutate(
        recent = in_window(date, 5 + grace) |
          in_window(ind_date, 5 + grace),
        long_survey = in_window(date, 10),
        long_either = in_window(date, 10) | in_window(ind_date, 10),
        long_grace = in_window(date, 10 + grace),
        long_12 = in_window(date, 12)
      ) |>
      summarise(
        n_recent = sum(recent), n_long = sum(long_survey),
        n_long_either = sum(long_either),
        n_long_grace = sum(long_grace), n_long_12 = sum(long_12),
        .by = iso3c
      ) |>
      mutate(
        date = year,
        minimal = case_when(n_recent >= 2 ~ 1, n_long >= 2 ~ 0.5,
                            .default = 0),
        either_date = case_when(n_recent >= 2 ~ 1,
                               n_long_either >= 2 ~ 0.5, .default = 0),
        long_with_grace = case_when(n_recent >= 2 ~ 1,
                                   n_long_grace >= 2 ~ 0.5, .default = 0),
        fixed_12 = case_when(n_recent >= 2 ~ 1, n_long_12 >= 2 ~ 0.5,
                             .default = 0)
      )
  })
}

params <- load_params()
vintages <- tibble::tibble(
  vintage = c("202511", "202611-preview"),
  end_date = c(2024, 2025),
  raw_file = c("UNICEF-CME_DF_2021_WQ-1.0-download.csv", "UN IGME 2025.csv"),
  output = c("03_output_data/SPI_data.csv",
             "replication/spi-rep/preview-p0p1/SPI_data.csv")
)
distributions <- list()
summaries <- list()
source_summaries <- list()
comparisons <- list()
year_summaries <- list()
latest_changes <- list()
alternatives <- list()
all_changes <- list()
all_sources <- list()
index_summaries <- list()
legacy_agreement <- list()
baseline_exception_checks <- list()
duplicate_keys <- list()
policy_cells <- list()
rank_changes <- list()
saved_index_checks <- list()

# Execute the actual notebook's scoring loop on identical prepared records,
# holding reader/country matching differences fixed.
rmd <- readLines("02_programs/01-SPI_data_prep.Rmd", warn = FALSE)
chunk_start <- grep("^```\\{r aki_3.3\\}", rmd)
chunk_end <- chunk_start + which(rmd[(chunk_start + 1):length(rmd)] ==
                                 "```")[[1]]
chunk <- rmd[seq.int(chunk_start + 1, chunk_end - 1)]
loop_start <- grep("^for \\(reference_year in 2004:end_date\\)", chunk)
loop_end <- grep("^#now append together and save", chunk) - 1L
legacy_loop <- parse(text = chunk[seq.int(loop_start, loop_end)])

for (i in seq_len(nrow(vintages))) {
  vintage <- vintages$vintage[[i]]
  p <- params
  p$end_date <- vintages$end_date[[i]]
  p$span <- 2004:p$end_date
  p$unigme_file <- vintages$raw_file[[i]]
  message("Auditing ", vintage)
  data <- suppressMessages(suppressWarnings(read_child_mortality_data(p)))
  current <- score_child_mortality(data, p) |>
    rename(current = SPI.D1.5.CHLD.MORT)
  legacy_env <- new.env(parent = globalenv())
  legacy_env$D3.3.AKI.MORT <- data
  legacy_env$end_date <- p$end_date
  suppressMessages(eval(legacy_loop, envir = legacy_env))
  legacy <- bind_rows(mget(paste0("D3.3.AKI_", p$span),
                          envir = legacy_env)) |>
    rename(legacy = SPI.D1.5.CHLD.MORT)
  legacy_check <- left_join(current, legacy, by = c("iso3c", "date"))
  stopifnot(all(legacy_check$current == legacy_check$legacy))
  legacy_agreement[[i]] <- tibble::tibble(
    vintage = vintage, compared_cells = nrow(legacy_check),
    mismatches = sum(legacy_check$current != legacy_check$legacy)
  )
  proposed <- proposed_score(data, p) |>
    rename(proposed = SPI.D1.5.CHLD.MORT)
  counted <- count_scores(data, p)
  check <- left_join(proposed, counted, by = c("iso3c", "date"))
  stopifnot(all(check$proposed == check$minimal))

  supplied <- readr::read_csv(vintages$output[[i]], show_col_types = FALSE)
  stopifnot(!anyDuplicated(supplied[c("iso3c", "date")]))
  distributions[[i]] <- supplied |>
    count(date, SPI.D1.5.CHLD.MORT, name = "cells") |>
    mutate(vintage = vintage)
  grid <- supplied |>
    select(iso3c, date, supplied = SPI.D1.5.CHLD.MORT) |>
    left_join(current, by = c("iso3c", "date")) |>
    left_join(proposed, by = c("iso3c", "date")) |>
    left_join(counted, by = c("iso3c", "date")) |>
    mutate(across(c(current, proposed, minimal, either_date,
                    long_with_grace, fixed_12), ~ coalesce(.x, 0)),
           delta = proposed - current, vintage = vintage)
  stopifnot(all(grid$proposed == grid$minimal))
  stopifnot(all(grid$delta %in% c(0, 0.5)))
  stopifnot(all(grid$proposed[grid$current == 1] == 1))
  comparisons[[i]] <- grid |>
    filter(current != supplied) |>
    select(vintage, iso3c, date, supplied, current)
  if (vintage == "202511") {
    exceptions <- readr::read_csv(
      "tests/fixtures/exceptions/E6_d15_country_matching.csv",
      show_col_types = FALSE,
      col_types = readr::cols(.default = readr::col_character())
    ) |>
      filter(file == "SPI_data.csv", column == "SPI.D1.5.CHLD.MORT") |>
      transmute(
        iso3c = stringr::str_extract(key, "(?<=iso3c=)[^;]+"),
        date = as.numeric(stringr::str_extract(key, "(?<=date=)[0-9]+")),
        baseline_value = as.numeric(baseline), new_value = as.numeric(new)
      )
    mismatch_check <- left_join(comparisons[[i]], exceptions,
                                by = c("iso3c", "date"))
    stopifnot(nrow(mismatch_check) == nrow(exceptions))
    stopifnot(all(mismatch_check$supplied == mismatch_check$baseline_value))
    stopifnot(all(mismatch_check$current == mismatch_check$new_value))
    baseline_exception_checks[[i]] <- mismatch_check
  }
  changed <- filter(grid, delta != 0)
  all_changes[[i]] <- changed
  summaries[[i]] <- tibble::tibble(
    vintage = vintage, total_cells = nrow(grid),
    supplied_half = sum(grid$supplied == 0.5, na.rm = TRUE),
    baseline_mismatches = sum(grid$current != grid$supplied, na.rm = TRUE),
    affected_cells = nrow(changed),
    affected_economies = n_distinct(changed$iso3c),
    latest_affected = sum(changed$date == p$end_date)
  )
  year_summaries[[i]] <- grid |>
    summarise(cells = n(), affected = sum(delta != 0), .by = date) |>
    mutate(vintage = vintage)
  latest_changes[[i]] <- changed |>
    filter(date == p$end_date) |>
    left_join(distinct(supplied, iso3c, country), by = "iso3c")
  alternatives[[i]] <- grid |>
    summarise(
      either_date_extra = sum(either_date != minimal),
      long_grace_extra = sum(long_with_grace != minimal),
      fixed_12_extra = sum(fixed_12 != minimal),
      either_date_latest = sum(either_date != minimal & date == p$end_date),
      long_grace_latest = sum(long_with_grace != minimal & date == p$end_date),
      fixed_12_latest = sum(fixed_12 != minimal & date == p$end_date)
    ) |>
    mutate(vintage = vintage)
  policy_cells[[i]] <- grid |>
    filter(either_date != minimal | long_with_grace != minimal |
             fixed_12 != minimal)
  duplicate_keys[[i]] <- data |>
    add_count(iso3c, Series.Name, date, ind_date, name = "key_rows") |>
    filter(key_rows > 1) |>
    mutate(vintage = vintage)
  source_summaries[[i]] <- tibble::tibble(
    vintage = vintage, rows = nrow(data), economies = n_distinct(data$iso3c),
    missing_series_year = sum(is.na(data$date)),
    missing_indicator_year = sum(is.na(data$ind_date)),
    exact_duplicate_rows = sum(duplicated(data)),
    duplicate_observation_keys = sum(duplicated(
      data[c("iso3c", "Series.Name", "date", "ind_date")]
    )),
    source_series = nrow(distinct(data, iso3c, Series.Name, date))
  )
  # Keep supporting rows for latest-year changes (not just score totals).
  all_sources[[i]] <- data |>
    filter(iso3c %in% latest_changes[[i]]$iso3c,
           !is.na(date), date >= p$end_date - 10, date <= p$end_date) |>
    select(iso3c, country, date, ind_date, Series.Name,
           Series.Type, Series.Category, D3.CHLD.MORT) |>
    mutate(vintage = vintage)

  # Exercise the actual index builder twice, retaining supplied metadata and
  # population. Only the child-mortality fix changes between these runs;
  # E6 and all other existing differences are held fixed at supplied values.
  index_env <- new.env(parent = environment(build_index))
  index_env$offline_population <- select(supplied, iso3c, date, population)
  index_env$get_population <- eval(quote(function(params) offline_population),
                                   envir = index_env)
  offline_build_index <- build_index
  environment(offline_build_index) <- index_env
  index_params <- p
  index_params$country_metadata <- distinct(supplied, iso3c)
  make_index <- function(input, label) {
    index_params$estimation_write_dir <- file.path(out_dir, vintage, label)
    dir.create(index_params$estimation_write_dir, recursive = TRUE,
               showWarnings = FALSE)
    readr::write_csv(input, file.path(index_params$estimation_write_dir,
                                     "SPI_data.csv"))
    suppressMessages(offline_build_index(input, index_params))
  }
  index_before <- make_index(supplied, "baseline")
  fixed_input <- supplied |>
    left_join(select(grid, iso3c, date, delta), by = c("iso3c", "date")) |>
    mutate(SPI.D1.5.CHLD.MORT = SPI.D1.5.CHLD.MORT + delta) |>
    select(-delta)
  index_after <- make_index(fixed_input, "proposal")
  index_effect <- index_before |>
    select(iso3c, date, before = SPI.INDEX,
           pillar_before = SPI.INDEX.PIL1, dim_before = SPI.DIM1.5.INDEX) |>
    left_join(select(index_after, iso3c, date, after = SPI.INDEX,
                     pillar_after = SPI.INDEX.PIL1,
                     dim_after = SPI.DIM1.5.INDEX),
              by = c("iso3c", "date")) |>
    left_join(select(grid, iso3c, date, delta), by = c("iso3c", "date")) |>
    mutate(vintage = vintage)
  stopifnot(all(abs((index_effect$after - index_effect$before) -
                     4 * index_effect$delta) < 1e-10, na.rm = TRUE))
  stopifnot(all(abs((index_effect$pillar_after -
                     index_effect$pillar_before) -
                     20 * index_effect$delta) < 1e-10, na.rm = TRUE))
  stopifnot(all(abs((index_effect$dim_after - index_effect$dim_before) -
                     index_effect$delta / 5) < 1e-10, na.rm = TRUE))
  index_summaries[[i]] <- index_effect |>
    summarise(
      vintage = first(vintage), changed_indicator = sum(delta != 0),
      finite_overall_changes = sum(delta != 0 & !is.na(before)),
      missing_overall_affected = sum(delta != 0 & is.na(before)),
      latest_finite_overall_changes = sum(delta != 0 & !is.na(before) &
                                          date == p$end_date)
    )
  saved_index <- readr::read_csv(
    file.path(dirname(vintages$output[[i]]), "SPI_index.csv"),
    show_col_types = FALSE
  ) |>
    select(iso3c, date, saved_index = SPI.INDEX)
  saved_check <- left_join(index_effect, saved_index,
                          by = c("iso3c", "date"))
  saved_index_checks[[i]] <- saved_check |>
    summarise(
      vintage = first(vintage),
      differing_finite_values = sum(abs(before - saved_index) > 1e-10,
                                    na.rm = TRUE),
      differing_missingness = sum(is.na(before) != is.na(saved_index)),
      max_absolute_difference = max(abs(before - saved_index), na.rm = TRUE)
    )
  rank_changes[[i]] <- index_effect |>
    filter(date == p$end_date) |>
    mutate(rank_before = rank(-before, ties.method = "min", na.last = "keep"),
           rank_after = rank(-after, ties.method = "min", na.last = "keep")) |>
    left_join(distinct(supplied, iso3c, country), by = "iso3c")
  write_evidence(index_effect, paste0("index_effect_", vintage))
}

write_evidence(bind_rows(distributions), "supplied_distributions")
write_evidence(bind_rows(summaries), "impact_summary")
write_evidence(bind_rows(comparisons), "baseline_mismatches")
write_evidence(bind_rows(year_summaries), "impact_by_year")
write_evidence(bind_rows(latest_changes), "latest_affected")
write_evidence(bind_rows(alternatives), "policy_sensitivity")
write_evidence(bind_rows(source_summaries), "source_summary")
write_evidence(bind_rows(all_changes), "affected_cells")
write_evidence(bind_rows(all_sources), "latest_supporting_rows")
write_evidence(bind_rows(index_summaries), "index_summary")
write_evidence(bind_rows(legacy_agreement), "legacy_agreement")
write_evidence(bind_rows(baseline_exception_checks), "e6_verification")
write_evidence(bind_rows(duplicate_keys), "duplicate_observation_keys")
write_evidence(bind_rows(policy_cells), "policy_sensitivity_cells")
write_evidence(bind_rows(rank_changes), "latest_index_and_rank")
write_evidence(bind_rows(saved_index_checks), "saved_index_verification")

# Additional supplied baselines: archived published fixture and rebuilt 2024.
extra <- purrr::map_dfr(c("tests/fixtures/SPI_data.csv",
                         "replication/spi-rep/final/SPI_data.csv"),
  function(path) {
    readr::read_csv(path, show_col_types = FALSE) |>
      count(SPI.D1.5.CHLD.MORT, name = "cells") |>
      mutate(path = path)
  })
write_evidence(extra, "other_supplied_distributions")

raw_paths <- file.path(params$raw_dir, "1.5_DUIO", vintages$raw_file)
evidence_paths <- c(
  raw_paths, vintages$output,
  file.path(dirname(vintages$output), "SPI_index.csv"),
  "R/dim1_5.R", "02_programs/01-SPI_data_prep.Rmd", "R/index.R",
  "config/params.R", "01_raw_data/metadata/iso_codes.csv",
  "tests/fixtures/exceptions/E6_d15_country_matching.csv",
  ".cg-docs/brainstorms/2026-10-28-child-mortality-audit/audit.R"
)
hashes <- purrr::map_dfr(evidence_paths, function(path) {
  tibble::tibble(path = path, bytes = file.info(path)$size,
                sha256 = digest::digest(file = path, algo = "sha256"))
})
write_evidence(hashes, "input_hashes")
writeLines(c(
  "Command: Rscript --vanilla .cg-docs/brainstorms/2026-10-28-child-mortality-audit/audit.R",
  paste("Git revision:", system2("git", c("rev-parse", "HEAD"), stdout = TRUE)),
  "Client audit date: 2026-10-28 (Africa/Johannesburg)",
  "16 explicit synthetic cases; proposed scores match all expected values.",
  "Production code is unchanged; proposed patch applied in memory only.",
  "Real-data independent count oracle agrees with the minimal patch.",
  "Notebook scoring loop agrees with current scoring on identical records.",
  "202511 baseline mismatches exactly match the 63 E6 exception cells.",
  "Actual index builder confirms +2 overall points where nonmissing.",
  "All score changes are 0 to 0.5; all existing 1 scores are preserved.",
  capture.output(sessionInfo())
), file.path(out_dir, "run_record.txt"))
print(bind_rows(summaries), width = Inf)
print(bind_rows(alternatives), width = Inf)
print(bind_rows(source_summaries), width = Inf)
print(bind_rows(index_summaries), width = Inf)
message("Evidence written to ", out_dir)
