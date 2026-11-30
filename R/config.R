# Configuration ----

## These read the same environment variables as TypeSafe's Python SDK, with the same defaults.

#' Jev API configuration
#'
#' Read the API key, base URL, and default model from environment variables, and the default model and message verbosity from R options. The variables and defaults match TypeSafe's Python SDK.
#'
#' @details
#' | Function | Option | Variable | Default |
#' | -------- | ------ | -------- | ------- |
#' | `jev_backend()` | `coal.backend` | `TYPESAFE_BACKEND` | `typesafe` |
#' | `jev_key()` | none | `TYPESAFE_API_KEY` | none; unset is an error |
#' | `jev_base_url()` | none | `TYPESAFE_BASE_URL` (`typesafe`), `OLLAMA_HOST` (`ollama`) | `https://api.typesafe.ai` (`typesafe`), `http://localhost:11434` (`ollama`) |
#' | `jev_default_model()` | `coal.model` | `TYPESAFE_DEFAULT_MODEL` | `jev-latest` (`typesafe`), `nimble:9b` (`ollama`) |
#' | `jev_verbose()` | `coal.verbose` | none | `TRUE` |
#'
#' The backend is `typesafe` for TypeSafe's hosted API or `ollama` for a model served by a local Ollama server. The `ollama` backend sends no API key. For the backend and the default model, the option takes precedence over the environment variable, and either takes precedence over the built-in default.
#'
#' Keep the key in a `.env` file that is not under version control, and load it with [readRenviron()] or `dotenv::load_dot_env()`.
#'
#' @param backend `'typesafe'` or `'ollama'`. Defaults to `jev_backend()`.
#' @return A string, except `jev_verbose()`, which returns `TRUE` or `FALSE`.
#' @name jev_config
#' @examples
#' jev_base_url()
#' jev_default_model()
#' jev_default_model('ollama')
NULL

## The backends coal can talk to ----

jev_backends = c('typesafe', 'ollama')

#' @rdname jev_config
#' @export
jev_backend = function() {
    backend = getOption('coal.backend', '')
    if (!nzchar(backend)) backend = Sys.getenv('TYPESAFE_BACKEND')
    if (!nzchar(backend)) backend = 'typesafe'
    check_backend(backend)
}

#' Check that `backend` is one of the supported backends
#' @noRd
check_backend = function(backend, call = caller_env()) {
    if (!is.character(backend) || length(backend) != 1L || !backend %in% jev_backends) {
        cli_abort(
            '{.arg backend} must be one of {.or {.val {jev_backends}}}, not {.obj_type_friendly {backend}}.',
            call = call
        )
    }
    backend
}

#' @rdname jev_config
#' @export
jev_key = function() {
    key = Sys.getenv('TYPESAFE_API_KEY')
    if (!nzchar(key)) {
        cli_abort(c(
            'No Jev API key found.',
            'i' = 'Set the {.envvar TYPESAFE_API_KEY} environment variable, or put it in a {.file .env} file and load that file with {.fun readRenviron}.',
            'i' = 'Keys are at {.url https://console.typesafe.ai/keys}.'
        ))
    }
    key
}

#' @rdname jev_config
#' @export
jev_base_url = function(backend = jev_backend()) {
    check_backend(backend)
    if (backend == 'ollama') return(ollama_url())
    url = Sys.getenv('TYPESAFE_BASE_URL')
    if (nzchar(url)) url else 'https://api.typesafe.ai'
}

#' The Ollama server URL from `OLLAMA_HOST`, which may omit the scheme
#' @noRd
ollama_url = function() {
    host = Sys.getenv('OLLAMA_HOST')
    if (!nzchar(host)) return('http://localhost:11434')
    if (!grepl('^https?://', host)) host = paste0('http://', host)
    sub('/+$', '', host)
}

#' @rdname jev_config
#' @export
jev_default_model = function(backend = jev_backend()) {
    check_backend(backend)
    model = getOption('coal.model', '')
    if (nzchar(model)) return(model)
    model = Sys.getenv('TYPESAFE_DEFAULT_MODEL')
    if (nzchar(model)) model else backend_alias(backend)
}

#' The model a backend uses when none is chosen
#' @noRd
backend_alias = function(backend) {
    switch(backend, typesafe = 'jev-latest', ollama = 'nimble:9b')
}

#' @rdname jev_config
#' @export
jev_verbose = function() {
    isTRUE(getOption('coal.verbose', TRUE))
}
