terraform {
  required_version = ">= 1.7.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 6.0, < 8.0"
    }
  }

  # In a real setup each root keeps its state in its own bucket, e.g.:
  # backend "gcs" { bucket = "<shared-staging>-tfstate", prefix = "shared-staging" }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

locals {
  labels = {
    env        = "staging"
    owner      = "platform"
    managed-by = "terraform"
  }

  # Cloud Build creates the subscription behind each Pub/Sub trigger using the
  # Cloud Build service agent of the project where the trigger lives.
  teams_ci_cloudbuild_agent = "serviceAccount:service-${var.teams_ci_project_number}@gcp-sa-cloudbuild.iam.gserviceaccount.com"
}

# Identity of the staging deploy pipeline: the only publisher on the topic.
resource "google_service_account" "deploy" {
  project      = var.project_id
  account_id   = "staging-deploy"
  display_name = "Staging deploy pipeline (publishes affected-project events)"
}

module "event_bus" {
  source = "../../modules/event-bus"

  project_id        = var.project_id
  topic_name        = "staging-events"
  schema_definition = file("${path.root}/../../contracts/staging-event.avsc")
  publishers        = { staging-deploy = "serviceAccount:${google_service_account.deploy.email}" }
  consumers         = { teams-ci-cloudbuild = local.teams_ci_cloudbuild_agent }
  labels            = local.labels
}

module "nightly" {
  source = "../../modules/nightly"

  project_id = var.project_id
  region     = var.region
  topic_id   = module.event_bus.topic_id
}

# Cloud Scheduler publishes with the Cloud Scheduler service agent of this project.
resource "google_pubsub_topic_iam_member" "scheduler_publisher" {
  project = var.project_id
  topic   = module.event_bus.topic_name
  role    = "roles/pubsub.publisher"
  member  = "serviceAccount:service-${var.project_number}@gcp-sa-cloudscheduler.iam.gserviceaccount.com"
}
