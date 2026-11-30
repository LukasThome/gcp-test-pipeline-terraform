output "job_name" {
  value = google_cloud_scheduler_job.nightly.name
}

output "event" {
  description = "The broadcast event payload, exposed so it can be checked against the schema."
  value       = local.event
}
