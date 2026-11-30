## Backend selection ----

test_that('the backend comes from the option, then the variable, then the default', {
    withr::local_options(coal.backend = NULL)
    withr::local_envvar(TYPESAFE_BACKEND = NA)
    expect_equal(jev_backend(), 'typesafe')

    withr::local_envvar(TYPESAFE_BACKEND = 'ollama')
    expect_equal(jev_backend(), 'ollama')

    withr::local_options(coal.backend = 'typesafe')
    expect_equal(jev_backend(), 'typesafe')
})

test_that('an unknown backend is rejected', {
    local_fake_key()
    expect_error(jev_request('a state', fixture_spec(), backend = 'openai'), 'must be one of')
    withr::local_options(coal.backend = 'openai')
    expect_error(jev_backend(), 'must be one of')
})

test_that('the default model depends on the backend, and an explicit model wins', {
    withr::local_options(coal.model = NULL)
    withr::local_envvar(TYPESAFE_DEFAULT_MODEL = NA)
    expect_equal(jev_default_model('typesafe'), 'jev-latest')
    expect_equal(jev_default_model('ollama'), 'nimble:9b')

    withr::local_options(coal.model = 'nimble:latest')
    expect_equal(jev_default_model('ollama'), 'nimble:latest')
})

test_that('the Ollama URL honors OLLAMA_HOST with or without a scheme', {
    withr::local_envvar(OLLAMA_HOST = NA)
    expect_equal(jev_base_url('ollama'), 'http://localhost:11434')

    withr::local_envvar(OLLAMA_HOST = '192.168.1.5:11434')
    expect_equal(jev_base_url('ollama'), 'http://192.168.1.5:11434')

    withr::local_envvar(OLLAMA_HOST = 'https://gpu.example.org/')
    expect_equal(jev_base_url('ollama'), 'https://gpu.example.org')
})

test_that('TYPESAFE_BASE_URL does not affect the Ollama URL', {
    withr::local_envvar(TYPESAFE_BASE_URL = 'https://proxy.example.org', OLLAMA_HOST = NA)
    expect_equal(jev_base_url('typesafe'), 'https://proxy.example.org')
    expect_equal(jev_base_url('ollama'), 'http://localhost:11434')
})

## Requests ----

test_that('an Ollama request needs no key and sends no Authorization header', {
    withr::local_envvar(TYPESAFE_API_KEY = NA, OLLAMA_HOST = NA)
    req = jev_request('a state', fixture_spec(), backend = 'ollama')[[1]]

    expect_match(req$url, '^http://localhost:11434/v1/systemone$')
    expect_null(req$headers$Authorization)
    expect_equal(req$body$data$model, 'nimble:9b')
})

test_that('a TypeSafe request still requires a key and sends it', {
    withr::local_envvar(TYPESAFE_API_KEY = NA)
    expect_error(jev_request('a state', fixture_spec(), backend = 'typesafe'), 'No Jev API key')

    local_fake_key()
    req = jev_request('a state', fixture_spec(), backend = 'typesafe')[[1]]
    expect_false(is.null(req$headers$Authorization))
    expect_equal(req$body$data$model, 'jev-latest')
})

test_that('the Ollama request body has the same schema as the TypeSafe body', {
    req = jev_request('a state', fixture_spec(), backend = 'ollama')[[1]]
    body = jsonlite::fromJSON(request_json(req), simplifyVector = FALSE)
    expect_named(body, c('state', 'model', 'questions'))
})

test_that('the model message names any model other than the backend default', {
    expect_message(jev_request('a state', fixture_spec(), backend = 'ollama', verbose = TRUE), NA)
    expect_message(
        jev_request('a state', fixture_spec(), model = 'nimble:latest', backend = 'ollama', verbose = TRUE),
        'nimble:latest'
    )
    ## jev-latest is the default for TypeSafe only.
    expect_message(
        jev_request('a state', fixture_spec(), model = 'jev-latest', backend = 'ollama', verbose = TRUE),
        'jev-latest'
    )
})

test_that('Ollama refuses more than 64 questions per request', {
    many = rep(list(jev_noul('Does this convey urgency?')), 65) |>
        setNames(paste0('q', 1:65))

    expect_error(jev_request('a state', many, backend = 'ollama'), 'at most 64 questions')
    expect_length(jev_request('a state', many[1:64], backend = 'ollama'), 1)

    ## The limit belongs to nimble, not to the TypeSafe API.
    local_fake_key()
    expect_length(jev_request('a state', many, backend = 'typesafe'), 1)
})

## Responses ----

test_that('jev() parses an Ollama response, ignoring its extra fields', {
    body = fixture_body(
        list(department = fixture_choice(), frustration = fixture_score(), is_urgent = fixture_noul()),
        model = 'nimble:9b'
    )
    body$prompt_eval_cached_count = 574L
    sent_models = character(0)
    httr2::local_mocked_responses(function(req) {
        sent_models <<- c(sent_models, req$body$data$model)
        httr2::response_json(body = body)
    })

    answers = jev('a state', fixture_spec(), backend = 'ollama', progress = FALSE)

    ## jev() must send the Ollama default model, not jev-latest.
    expect_equal(sent_models, 'nimble:9b')
    expect_equal(nrow(answers), 1)
    expect_true(is.na(answers$.jev_error))
    expect_equal(answers$.jev_model, 'nimble:9b')
    expect_equal(answers$department, 'billing')
})

test_that('jev_models() reads the Ollama model list', {
    withr::local_envvar(TYPESAFE_API_KEY = NA)
    httr2::local_mocked_responses(function(req) {
        httr2::response_json(body = list(
            object = 'list',
            data = list(
                list(id = 'nimble:9b', object = 'model', owned_by = 'library'),
                list(id = 'gemma4:12b', object = 'model', owned_by = 'library')
            )
        ))
    })

    models = jev_models('ollama')

    expect_named(models, c('name', 'description', 'release_date'))
    expect_equal(models$name, c('nimble:9b', 'gemma4:12b'))
    expect_true(all(is.na(models$description)))
})
