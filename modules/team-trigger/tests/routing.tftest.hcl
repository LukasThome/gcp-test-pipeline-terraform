# Routing rules for a team trigger: what it reacts to and, more importantly,
# what it must ignore. Runs against a mocked Google provider (no GCP needed).
mock_provider "google" {}

variables {
  project_id  = "acme-teams-ci"
  team        = "checkout"
  event_types = ["DEPLOY_COMPLETED"]
  topic_id    = "projects/acme-shared-staging/topics/staging-events"
  repo_uri    = "https://github.com/acme/monorepo"
}

run "deploy_only_team_matches_its_own_team" {
  command = apply

  assert {
    condition     = google_cloudbuild_trigger.tests.filter == "(_TEAM == \"checkout\" && (_EVENT_TYPE == \"DEPLOY_COMPLETED\"))"
    error_message = "Unexpected filter: ${google_cloudbuild_trigger.tests.filter}"
  }

  assert {
    condition     = !strcontains(google_cloudbuild_trigger.tests.filter, "\"all\"")
    error_message = "A team that did not opt into the nightly must not match broadcast events."
  }
}

run "nightly_only_team_matches_broadcast_only" {
  command = apply

  variables {
    event_types = ["NIGHTLY_REGRESSION"]
  }

  assert {
    condition     = google_cloudbuild_trigger.tests.filter == "(_TEAM == \"all\" && _EVENT_TYPE == \"NIGHTLY_REGRESSION\")"
    error_message = "Unexpected filter: ${google_cloudbuild_trigger.tests.filter}"
  }
}

run "mixed_events_combine_team_and_broadcast_clauses" {
  command = apply

  variables {
    event_types = ["DEPLOY_COMPLETED", "CONTRACT_CHANGED", "NIGHTLY_REGRESSION"]
  }

  assert {
    condition = google_cloudbuild_trigger.tests.filter == join(" || ", [
      "(_TEAM == \"checkout\" && (_EVENT_TYPE == \"DEPLOY_COMPLETED\" || _EVENT_TYPE == \"CONTRACT_CHANGED\"))",
      "(_TEAM == \"all\" && _EVENT_TYPE == \"NIGHTLY_REGRESSION\")",
    ])
    error_message = "Unexpected filter: ${google_cloudbuild_trigger.tests.filter}"
  }
}

run "trigger_listens_to_the_shared_topic_and_reads_the_body" {
  command = apply

  assert {
    condition     = google_cloudbuild_trigger.tests.pubsub_config[0].topic == "projects/acme-shared-staging/topics/staging-events"
    error_message = "Trigger must subscribe to the topic in the shared project."
  }

  assert {
    condition     = google_cloudbuild_trigger.tests.substitutions["_TEAM"] == "$(body.message.data.team)"
    error_message = "_TEAM must come from the schema-validated message body."
  }

  assert {
    condition     = google_cloudbuild_trigger.tests.substitutions["_OWNER_TEAM"] == "checkout"
    error_message = "_OWNER_TEAM must be the team that owns the trigger."
  }
}

run "runner_can_only_write_logs" {
  command = apply

  assert {
    condition     = google_project_iam_member.runner_logs.role == "roles/logging.logWriter"
    error_message = "The test runner must stay least-privilege (logs only)."
  }

  assert {
    condition     = google_cloudbuild_trigger.tests.service_account == google_service_account.runner.id
    error_message = "The trigger must run as the team's own runner, not the default Cloud Build account."
  }
}

run "rejects_event_outside_the_contract" {
  command = plan

  variables {
    event_types = ["DEPLOY_STARTED"]
  }

  expect_failures = [var.event_types]
}

run "rejects_duplicate_events" {
  command = plan

  variables {
    event_types = ["DEPLOY_COMPLETED", "DEPLOY_COMPLETED"]
  }

  expect_failures = [var.event_types]
}

run "rejects_reserved_team_name" {
  command = plan

  variables {
    team = "all"
  }

  expect_failures = [var.team]
}

run "rejects_topic_name_without_project" {
  command = plan

  variables {
    topic_id = "staging-events"
  }

  expect_failures = [var.topic_id]
}
