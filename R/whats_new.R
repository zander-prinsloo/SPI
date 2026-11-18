# Reporting only: no estimation or source/release approvals are changed.

whats_new_abort <- function(message) {
  rlang::abort(message, class = "spi_whats_new_error")
}

whats_new_sha256 <- function(path) {
  if (!file.exists(path)) whats_new_abort(paste("Missing input:", path))
  digest::digest(file = path, algo = "sha256", serialize = FALSE)
}

whats_new_read_csv <- function(path) {
  if (!file.exists(path)) whats_new_abort(paste("Missing input:", path))
  read.csv(path, check.names = FALSE, stringsAsFactors = FALSE,
           na.strings = c("", "NA", "NaN"))
}

whats_new_validate_keys <- function(data, label = "input") {
  if (!all(c("iso3c", "date") %in% names(data))) {
    whats_new_abort(paste(label, "requires iso3c and date columns."))
  }
  if (anyNA(data$iso3c) || anyNA(data$date) || any(!nzchar(data$iso3c))) {
    whats_new_abort(paste(label, "contains missing economy/year keys."))
  }
  if (anyDuplicated(data[c("iso3c", "date")])) {
    whats_new_abort(paste(label, "contains duplicate economy/year keys."))
  }
  invisible(TRUE)
}

whats_new_load_inputs <- function(repo_root, current_dir, evidence_dir,
                                  reference_year = 2025L,
                                  previous_year = 2024L) {
  paths <- list(
    current_index = file.path(current_dir, "SPI_index.csv"),
    current_data = file.path(current_dir, "SPI_data.csv"),
    previous_index = sprintf(
      "01_raw_data/previous_vintages/SPI_index_%d.csv", previous_year
    ),
    previous_data = sprintf(
      "01_raw_data/previous_vintages/SPI_data_%d.csv", previous_year
    ),
    revision_index = file.path(evidence_dir, sprintf(
      "revision_index_%d.csv", reference_year
    )),
    revision_indicators = file.path(evidence_dir, sprintf(
      "revision_indicators_%d.csv", reference_year
    )),
    revision_new_year = file.path(evidence_dir, sprintf(
      "revision_new_year_%d.csv", reference_year
    )),
    vintage_diff = file.path(evidence_dir, sprintf(
      "vintage_diff_%d.csv", reference_year
    ))
  )
  inputs <- lapply(paths, function(path) {
    whats_new_read_csv(file.path(repo_root, path))
  })
  for (name in c("current_index", "current_data", "previous_index",
                 "previous_data")) {
    whats_new_validate_keys(inputs[[name]], name)
  }
  required <- c("SPI.INDEX", paste0("SPI.INDEX.PIL", 1:5))
  for (name in c("current_index", "previous_index")) {
    if (!all(required %in% names(inputs[[name]]))) {
      whats_new_abort(paste(name, "is missing SPI score columns."))
    }
  }
  if (max(inputs$current_index$date) != reference_year ||
      max(inputs$previous_index$date) != previous_year) {
    whats_new_abort("The input vintages do not match the release years.")
  }
  inputs$paths <- paths
  return(inputs)
}

whats_new_validate_inventory <- function(path, repo_root, inputs) {
  metadata <- jsonlite::fromJSON(path, simplifyVector = FALSE)
  if (metadata$schema_version != "spi-whats-new-inputs-v1") {
    whats_new_abort("Unsupported report inventory schema.")
  }
  for (item in metadata$files) {
    actual <- whats_new_sha256(file.path(repo_root, item$path))
    if (!identical(actual, item$sha256)) {
      whats_new_abort(paste("Input hash mismatch:", item$path))
    }
  }
  for (role in names(inputs$paths)) {
    entries <- Filter(function(item) item$role == role, metadata$files)
    if (length(entries) != 1L ||
        !identical(entries[[1L]]$path, inputs$paths[[role]])) {
      whats_new_abort(paste("Inventory does not cover selected input:", role))
    }
  }
  return(metadata)
}

whats_new_dimension_from_indicator <- function(indicator) {
  vapply(indicator, function(value) {
    if (grepl("^SPI.D3\\.", value)) return("D3")
    if (grepl("^SPI.D5\\.", value)) return("D5")
    sub("^SPI\\.(D[0-9]+\\.[0-9]+).*", "\\1", value)
  }, character(1), USE.NAMES = FALSE)
}

whats_new_measure_labels <- function(measures) {
  lookup <- c(
    "SPI.INDEX" = "Overall SPI",
    "SPI.INDEX.PIL1" = "Data use",
    "SPI.INDEX.PIL2" = "Data services",
    "SPI.INDEX.PIL3" = "Data products",
    "SPI.INDEX.PIL4" = "Data sources",
    "SPI.INDEX.PIL5" = "Data infrastructure"
  )
  unname(lookup[measures])
}

whats_new_revision_dimension_summary <- function(vintage_diff) {
  groups <- split(vintage_diff, vintage_diff$dimension)
  result <- lapply(groups, function(data) {
    before <- as.numeric(data$previous)
    after <- as.numeric(data$current)
    data.frame(
      dimension = data$dimension[1L], policy = data$policy[1L],
      cells = nrow(data), economies = length(unique(data$iso3c)),
      added = sum(is.na(before) & !is.na(after)),
      removed = sum(!is.na(before) & is.na(after)),
      status = if (any(data$status == "blocking")) {
        "pending approval"
      } else "reported"
    )
  })
  result <- do.call(rbind, result)
  rownames(result) <- NULL
  return(result)
}

whats_new_index_summary <- function(revision_index, year = 2024L) {
  measures <- c("SPI.INDEX", paste0("SPI.INDEX.PIL", 1:5))
  result <- lapply(measures, function(measure) {
    data <- revision_index[revision_index$year == year &
                             revision_index$measure == measure, ]
    both <- is.finite(data$previous) & is.finite(data$current)
    delta <- data$current[both] - data$previous[both]
    data.frame(
      measure = measure, comparable = sum(both),
      revised = sum(abs(delta) > 1e-9 * pmax(
        1, abs(data$previous[both]), abs(data$current[both])
      )),
      added = sum(is.na(data$previous) & !is.na(data$current)),
      dropped = sum(!is.na(data$previous) & is.na(data$current)),
      mean_abs_change = mean(abs(delta)),
      max_abs_change = max(abs(delta)),
      rank_moved = sum(data$previous_rank[both] != data$current_rank[both],
                       na.rm = TRUE),
      previous_mean = mean(data$previous[both]),
      current_mean = mean(data$current[both])
    )
  })
  return(do.call(rbind, result))
}

whats_new_annual_summary <- function(current_index, previous_year = 2024L,
                                     reference_year = 2025L) {
  measures <- c("SPI.INDEX", paste0("SPI.INDEX.PIL", 1:5))
  before <- current_index[current_index$date == previous_year, ]
  after <- current_index[current_index$date == reference_year, ]
  joined <- merge(before, after, by = "iso3c", suffixes = c(".old", ".new"))
  result <- lapply(measures, function(measure) {
    old <- joined[[paste0(measure, ".old")]]
    new <- joined[[paste0(measure, ".new")]]
    both <- is.finite(old) & is.finite(new)
    data.frame(measure = measure, comparable = sum(both),
               previous_mean = mean(old[both]), current_mean = mean(new[both]),
               change = mean(new[both] - old[both]))
  })
  return(do.call(rbind, result))
}

whats_new_balanced_trend <- function(index, years = 2016:2025) {
  eligible <- index[index$date %in% years & is.finite(index$SPI.INDEX), ]
  counts <- table(eligible$iso3c)
  codes <- names(counts[counts == length(years)])
  result <- lapply(years, function(year) {
    values <- eligible$SPI.INDEX[eligible$date == year &
                                  eligible$iso3c %in% codes]
    data.frame(year = year, economies = length(codes), mean_score = mean(values))
  })
  return(do.call(rbind, result))
}

whats_new_table <- function(data, widths, digits = 1L) {
  ft <- flextable::flextable(data)
  ft <- flextable::font(ft, fontname = "Arial", part = "all")
  ft <- flextable::fontsize(ft, size = 9, part = "all")
  ft <- flextable::color(ft, color = "#263746", part = "all")
  ft <- flextable::bold(ft, part = "header")
  ft <- flextable::bg(ft, bg = "#EAF1F7", part = "header")
  ft <- flextable::border_remove(ft)
  rule <- officer::fp_border(color = "#617D94", width = 0.6)
  ft <- flextable::hline_bottom(ft, border = rule, part = "header")
  ft <- flextable::hline_bottom(ft, border = rule, part = "body")
  ft <- flextable::padding(ft, padding = 5, part = "all")
  ft <- flextable::valign(ft, valign = "top", part = "all")
  numeric <- which(vapply(data, is.numeric, logical(1)))
  integers <- which(vapply(data, is.integer, logical(1)))
  if (length(numeric)) {
    ft <- flextable::colformat_double(ft, j = numeric, digits = digits,
                                      na_str = "\u2014", big.mark = ",")
    ft <- flextable::align(ft, j = numeric, align = "right", part = "all")
  }
  if (length(integers)) {
    ft <- flextable::colformat_int(ft, j = integers, big.mark = ",")
  }
  for (j in seq_along(widths)) ft <- flextable::width(ft, j = j, width = widths[j])
  ft <- flextable::set_table_properties(
    ft, layout = "fixed", align = "left",
    opts_word = list(split = FALSE, repeat_headers = TRUE, keep_with_next = FALSE)
  )
  return(ft)
}

whats_new_theme <- function() {
  # The retained project environment does not include wbplot. Its optional
  # theme is used when available; the static print fallback adds no dependency.
  base <- if (requireNamespace("wbplot", quietly = TRUE)) {
    wbplot::theme_wb(chartType = "scatter")
  } else ggplot2::theme_bw(base_size = 10, base_family = "Arial")
  base + ggplot2::theme(
    panel.border = ggplot2::element_blank(),
    panel.grid.minor = ggplot2::element_blank(),
    panel.grid.major = ggplot2::element_line(color = "#E6EBEF", linewidth = 0.3),
    axis.ticks = ggplot2::element_blank(),
    axis.title = ggplot2::element_text(size = 9, color = "#526371"),
    axis.text = ggplot2::element_text(size = 9, color = "#263746"),
    plot.margin = ggplot2::margin(5, 14, 5, 5),
    plot.caption = ggplot2::element_text(hjust = 0, size = 8, color = "#526371")
  )
}
