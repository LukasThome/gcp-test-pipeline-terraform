output "trigger_name" {
  value = google_cloudbuild_trigger.tests.name
}

output "filter" {
  description = "CEL filter applied to every message on the shared topic."
  value       = local.filter
}

output "runner_service_account_email" {
  value = google_service_account.runner.email
}
