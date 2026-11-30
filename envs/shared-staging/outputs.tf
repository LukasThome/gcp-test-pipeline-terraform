output "topic_id" {
  description = "Pass this to every team folder in envs/teams-ci."
  value       = module.event_bus.topic_id
}

output "deploy_service_account" {
  value = google_service_account.deploy.email
}
