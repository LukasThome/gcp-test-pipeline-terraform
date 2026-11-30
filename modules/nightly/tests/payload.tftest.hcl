mock_provider "google" {}

variables {
  project_id = "acme-shared-staging"
  topic_id   = "projects/acme-shared-staging/topics/staging-events"
}

run "publishes_a_broadcast_nightly_event" {
  command = apply

  assert {
    condition     = jsondecode(base64decode(google_cloud_scheduler_job.nightly.pubsub_target[0].data)).event_type == "NIGHTLY_REGRESSION"
    error_message = "The scheduler must publish NIGHTLY_REGRESSION."
  }

  assert {
    condition     = jsondecode(base64decode(google_cloud_scheduler_job.nightly.pubsub_target[0].data)).team == "all"
    error_message = "The nightly is a broadcast (team = all) so every opted-in team runs."
  }

  assert {
    condition     = google_cloud_scheduler_job.nightly.pubsub_target[0].topic_name == var.topic_id
    error_message = "The scheduler must publish to the shared topic."
  }
}

run "weekdays_only_by_default" {
  command = apply

  assert {
    condition     = google_cloud_scheduler_job.nightly.schedule == "0 3 * * 1-5"
    error_message = "Default schedule changed."
  }
}

run "rejects_malformed_cron" {
  command = plan

  variables {
    schedule = "every night"
  }

  expect_failures = [var.schedule]
}
