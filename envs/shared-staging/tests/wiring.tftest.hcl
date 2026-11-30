# Wiring of the shared project: the topic id handed to the teams project and
# the scheduler identity that publishes the nightly.
mock_provider "google" {
  override_resource {
    target = module.event_bus.google_pubsub_topic.events
    values = {
      id   = "projects/acme-shared-staging/topics/staging-events"
    }
  }
}

run "exposes_the_full_topic_id_for_other_projects" {
  command = apply

  assert {
    condition     = output.topic_id == "projects/acme-shared-staging/topics/staging-events"
    error_message = "Team folders need the full topic id, not just the name."
  }
}

run "scheduler_agent_can_publish" {
  command = apply

  assert {
    condition     = google_pubsub_topic_iam_member.scheduler_publisher.member == "serviceAccount:service-111111111111@gcp-sa-cloudscheduler.iam.gserviceaccount.com"
    error_message = "The Cloud Scheduler service agent of this project must be able to publish."
  }
}

run "rejects_project_id_where_a_number_is_expected" {
  command = plan

  variables {
    teams_ci_project_number = "acme-teams-ci"
  }

  expect_failures = [var.teams_ci_project_number]
}
