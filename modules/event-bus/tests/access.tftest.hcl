# Who can publish and who can consume the shared topic, plus the guarantees
# every message gets (schema, retention, dead-lettering on the audit path).
mock_provider "google" {}

variables {
  project_id        = "acme-shared-staging"
  publisher_members = ["serviceAccount:staging-deploy@acme-shared-staging.iam.gserviceaccount.com"]
  consumer_members  = ["serviceAccount:service-222222222222@gcp-sa-cloudbuild.iam.gserviceaccount.com"]
  schema_definition = <<-JSON
    {"type": "record", "name": "StagingEvent", "fields": [{"name": "team", "type": "string"}]}
  JSON
}

run "publishers_and_consumers_get_separate_roles" {
  command = apply

  assert {
    condition     = google_pubsub_topic_iam_member.publishers["serviceAccount:staging-deploy@acme-shared-staging.iam.gserviceaccount.com"].role == "roles/pubsub.publisher"
    error_message = "The deploy pipeline must be able to publish."
  }

  assert {
    condition     = google_pubsub_topic_iam_member.consumers["serviceAccount:service-222222222222@gcp-sa-cloudbuild.iam.gserviceaccount.com"].role == "roles/pubsub.subscriber"
    error_message = "The teams CI project must only be able to subscribe."
  }

  assert {
    condition     = length(google_pubsub_topic_iam_member.publishers) == 1
    error_message = "No principal other than the declared publishers may publish."
  }
}

run "topic_enforces_the_schema" {
  command = apply

  assert {
    condition     = google_pubsub_topic.events.schema_settings[0].encoding == "JSON"
    error_message = "Messages must be validated as JSON against the Avro schema."
  }

  assert {
    condition     = google_pubsub_schema.event.type == "AVRO"
    error_message = "The contract is an Avro schema."
  }
}

run "audit_subscription_dead_letters" {
  command = apply

  assert {
    condition     = google_pubsub_subscription.audit.dead_letter_policy[0].dead_letter_topic == google_pubsub_topic.dead_letter.id
    error_message = "Undeliverable messages must end up in the DLQ."
  }

  assert {
    condition     = google_pubsub_subscription.audit.dead_letter_policy[0].max_delivery_attempts == 5
    error_message = "Default delivery attempts changed."
  }
}

run "rejects_a_principal_that_publishes_and_consumes" {
  command = plan

  variables {
    consumer_members = ["serviceAccount:staging-deploy@acme-shared-staging.iam.gserviceaccount.com"]
  }

  expect_failures = [google_pubsub_topic.events]
}

run "rejects_humans_as_publishers" {
  command = plan

  variables {
    publisher_members = ["user:someone@example.com"]
  }

  expect_failures = [var.publisher_members]
}

run "rejects_dlq_attempts_out_of_range" {
  command = plan

  variables {
    max_delivery_attempts = 3
  }

  expect_failures = [var.max_delivery_attempts]
}
