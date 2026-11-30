terraform {
  required_version = ">= 1.7.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 6.0, < 8.0"
    }
  }
}

# The contract lives in /contracts so the publisher script and its tests
# validate against exactly the same schema that Pub/Sub enforces.
resource "google_pubsub_schema" "event" {
  project    = var.project_id
  name       = "${var.topic_name}-schema"
  type       = "AVRO"
  definition = var.schema_definition
}

resource "google_pubsub_topic" "events" {
  project                    = var.project_id
  name                       = var.topic_name
  message_retention_duration = var.message_retention
  labels                     = var.labels

  schema_settings {
    schema   = google_pubsub_schema.event.id
    encoding = "JSON"
  }

  lifecycle {
    precondition {
      condition     = length(setintersection(toset(values(var.publishers)), toset(values(var.consumers)))) == 0
      error_message = "A principal cannot both publish and consume: keep producers (deploy pipeline) and consumers (team triggers) separate."
    }
  }
}

# Dead-letter topic for the audit subscription. Cloud Build creates and owns
# the subscriptions behind each team trigger, so this module cannot attach a
# dead-letter policy to them; the audit subscription is where undeliverable
# or malformed traffic becomes visible.
resource "google_pubsub_topic" "dead_letter" {
  project = var.project_id
  name    = "${var.topic_name}-dlq"
  labels  = var.labels
}

resource "google_pubsub_subscription" "audit" {
  project                    = var.project_id
  name                       = "${var.topic_name}-audit"
  topic                      = google_pubsub_topic.events.id
  message_retention_duration = var.message_retention
  ack_deadline_seconds       = 60
  labels                     = var.labels

  dead_letter_policy {
    dead_letter_topic     = google_pubsub_topic.dead_letter.id
    max_delivery_attempts = var.max_delivery_attempts
  }

  retry_policy {
    minimum_backoff = "10s"
    maximum_backoff = "600s"
  }
}

# Keyed by static names (not by member) so callers can pass emails of service
# accounts created in the same apply: for_each keys must be known at plan time.
resource "google_pubsub_topic_iam_member" "publishers" {
  for_each = var.publishers

  project = var.project_id
  topic   = google_pubsub_topic.events.name
  role    = "roles/pubsub.publisher"
  member  = each.value
}

# Consumers only need to attach subscriptions to the topic (Cloud Build does
# this on their behalf); they never get publish rights.
resource "google_pubsub_topic_iam_member" "consumers" {
  for_each = var.consumers

  project = var.project_id
  topic   = google_pubsub_topic.events.name
  role    = "roles/pubsub.subscriber"
  member  = each.value
}
