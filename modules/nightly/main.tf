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
  # Broadcast event: every team that opted into NIGHTLY_REGRESSION runs.
  # Shape must match contracts/staging-event.avsc.
  event = {
    event_type   = "NIGHTLY_REGRESSION"
    team         = "all"
    project      = "*"
    sha          = "HEAD"
    env          = "staging"
    published_at = "scheduled"
  }
}

resource "google_cloud_scheduler_job" "nightly" {
  project     = var.project_id
  region      = var.region
  name        = "nightly-regression"
  description = "Publishes a NIGHTLY_REGRESSION broadcast to the shared topic."
  schedule    = var.schedule
  time_zone   = var.time_zone

  pubsub_target {
    topic_name = var.topic_id
    data       = base64encode(jsonencode(local.event))
  }

  retry_config {
    retry_count = 1
  }
}
