terraform {
  required_version = ">= 1.7.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 6.0, < 8.0"
    }
  }
}

locals {
  nightly = "NIGHTLY_REGRESSION"

  # Events that carry a specific team (published per affected Nx project).
  team_scoped_events = [for e in var.event_types : e if e != local.nightly]

  team_clause = length(local.team_scoped_events) == 0 ? [] : [
    format(
      "(_TEAM == \"%s\" && (%s))",
      var.team,
      join(" || ", [for e in local.team_scoped_events : format("_EVENT_TYPE == \"%s\"", e)])
    )
  ]

  # The nightly regression is a broadcast (team = "all"), so it is matched
  # separately and only for teams that opted into it.
  nightly_clause = contains(var.event_types, local.nightly) ? [
    format("(_TEAM == \"all\" && _EVENT_TYPE == \"%s\")", local.nightly)
  ] : []

  filter = join(" || ", concat(local.team_clause, local.nightly_clause))
}

# One runner identity per team: a team's tests can only write logs, nothing else.
resource "google_service_account" "runner" {
  project      = var.project_id
  account_id   = "${var.team}-tests"
  display_name = "Test runner for team ${var.team}"
}

resource "google_project_iam_member" "runner_logs" {
  project = var.project_id
  role    = "roles/logging.logWriter"
  member  = "serviceAccount:${google_service_account.runner.email}"
}

resource "google_cloudbuild_trigger" "tests" {
  project         = var.project_id
  location        = var.location
  name            = "${var.team}-tests"
  description     = "Runs ${var.team} tests for: ${join(", ", var.event_types)}"
  service_account = google_service_account.runner.id
  tags            = ["team-${var.team}", "managed-by-terraform"]

  pubsub_config {
    topic = var.topic_id
  }

  # Routing fields come from the message body, which the topic schema
  # validates on publish, so a trigger never sees a half-formed event.
  substitutions = {
    _TEAM       = "$(body.message.data.team)"
    _EVENT_TYPE = "$(body.message.data.event_type)"
    _PROJECT    = "$(body.message.data.project)"
    _SHA        = "$(body.message.data.sha)"
    _OWNER_TEAM = var.team
  }

  filter = local.filter

  source_to_build {
    uri       = var.repo_uri
    ref       = var.repo_ref
    repo_type = "GITHUB"
  }

  git_file_source {
    path      = var.build_config_path
    uri       = var.repo_uri
    revision  = var.repo_ref
    repo_type = "GITHUB"
  }
}
