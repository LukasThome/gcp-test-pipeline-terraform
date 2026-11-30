# Owned by team payments. Each team folder is its own Terraform root with its own
# state, so a team can change its triggers without touching anyone else's.
terraform {
  required_version = ">= 1.7.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 6.0, < 8.0"
    }
  }

  # backend "gcs" { bucket = "<teams-ci>-tfstate", prefix = "team-payments" }
}

provider "google" {
  project = var.project_id
}

# Payments is the most critical flow, so it consumes every event.
module "tests" {
  source = "../../../modules/team-trigger"

  project_id  = var.project_id
  team        = "payments"
  event_types = ["DEPLOY_COMPLETED", "NIGHTLY_REGRESSION", "CONTRACT_CHANGED"]
  topic_id    = var.shared_topic_id
  repo_uri    = var.repo_uri
}

output "filter" {
  value = module.tests.filter
}
