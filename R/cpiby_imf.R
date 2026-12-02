# Helpers for joining IMF CPIBY source sheets by IMF country code.

cpiby_imf_abort <- function(message) {
  if (requireNamespace("rlang", quietly = TRUE)) {
    rlang::abort(message, call = NULL)
  }
  stop(message, call. = FALSE)
}

cpiby_imf_normalize_code <- function(value) {
  output <- trimws(as.character(value))
  missing_value <- is.na(output) | !nzchar(output)
  numeric_value <- suppressWarnings(as.numeric(output))
  whole_number <- !missing_value & !is.na(numeric_value) &
    is.finite(numeric_value) & numeric_value == floor(numeric_value)

  output[whole_number] <- sprintf(
    "%03d",
    as.integer(numeric_value[whole_number])
  )
  output[missing_value] <- NA_character_
  output
}

cpiby_imf_country_key <- function(value) {
  output <- trimws(as.character(value))
  missing_value <- is.na(output) | !nzchar(output)
  output <- tolower(gsub("[[:space:]]+", " ", output))
  output[missing_value] <- NA_character_
  output
}

cpiby_imf_require_columns <- function(data, columns, label) {
  missing_columns <- setdiff(columns, names(data))
  if (length(missing_columns) > 0L) {
    cpiby_imf_abort(sprintf(
      "%s is missing required columns: %s.",
      label,
      paste(missing_columns, collapse = ", ")
    ))
  }
  invisible(data)
}

cpiby_imf_validate_source <- function(data, label,
                                      required = c("IMF_code",
                                                   "IMF_country")) {
  cpiby_imf_require_columns(data, required, label)
  output <- as.data.frame(data, stringsAsFactors = FALSE)
  output$IMF_code <- cpiby_imf_normalize_code(output$IMF_code)
  output$IMF_country <- as.character(output$IMF_country)

  nonmissing_code <- !is.na(output$IMF_code)
  duplicate_code <- duplicated(output$IMF_code) |
    duplicated(output$IMF_code, fromLast = TRUE)
  if (any(nonmissing_code & duplicate_code)) {
    duplicate_codes <- unique(output$IMF_code[nonmissing_code & duplicate_code])
    cpiby_imf_abort(sprintf(
      "%s contains duplicate IMF codes: %s.",
      label,
      paste(duplicate_codes, collapse = ", ")
    ))
  }

  output
}

cpiby_imf_country_name_audit <- function(cpi_reference, coicop_weights) {
  reference <- cpiby_imf_validate_source(
    cpi_reference,
    "CPI reference data"
  )
  weights <- cpiby_imf_validate_source(
    coicop_weights,
    "COICOP weights data",
    required = c("IMF_code", "IMF_country", "iso3c", "last_change")
  )

  reference_name <- cpiby_imf_country_key(reference$IMF_country)
  weights_name <- cpiby_imf_country_key(weights$IMF_country)
  name_match <- match(reference_name, weights_name)
  code_match <- match(reference$IMF_code, weights$IMF_code)
  name_match[is.na(reference_name)] <- NA_integer_
  code_match[is.na(reference$IMF_code)] <- NA_integer_

  name_only_index <- which(!is.na(name_match) & is.na(code_match))
  code_name_mismatch_index <- which(
    !is.na(code_match) &
      reference_name != weights_name[code_match]
  )

  name_only <- data.frame(
    IMF_code = reference$IMF_code[name_only_index],
    IMF_country = reference$IMF_country[name_only_index],
    matched_IMF_code = weights$IMF_code[name_match[name_only_index]],
    stringsAsFactors = FALSE
  )
  code_name_mismatches <- data.frame(
    IMF_code = reference$IMF_code[code_name_mismatch_index],
    reference_country = reference$IMF_country[code_name_mismatch_index],
    weights_country = weights$IMF_country[
      code_match[code_name_mismatch_index]
    ],
    stringsAsFactors = FALSE
  )

  list(
    name_only = name_only,
    code_name_mismatches = code_name_mismatches,
    name_matches = sum(!is.na(name_match)),
    code_matches = sum(!is.na(code_match))
  )
}

cpiby_imf_join_sources <- function(cpi_reference, coicop_weights) {
  reference <- cpiby_imf_validate_source(
    cpi_reference,
    "CPI reference data"
  )
  weights <- cpiby_imf_validate_source(
    coicop_weights,
    "COICOP weights data",
    required = c("IMF_code", "IMF_country", "iso3c", "last_change")
  )
  join_columns <- intersect(c("iso3c", "last_change"), names(reference))
  if (length(join_columns) > 0L) {
    cpiby_imf_abort(sprintf(
      "CPI reference data already contains join output columns: %s.",
      paste(join_columns, collapse = ", ")
    ))
  }

  matches <- match(reference$IMF_code, weights$IMF_code)
  output <- reference
  output$iso3c <- weights$iso3c[matches]
  output$last_change <- weights$last_change[matches]
  attr(output, "cpiby_country_name_audit") <-
    cpiby_imf_country_name_audit(reference, weights)
  output
}
