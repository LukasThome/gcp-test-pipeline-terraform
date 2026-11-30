output "topic_id" {
  description = "Full topic id (projects/<project>/topics/<name>), used by team triggers in other projects."
  value       = google_pubsub_topic.events.id
}

output "topic_name" {
  value = google_pubsub_topic.events.name
}

output "dead_letter_topic_id" {
  value = google_pubsub_topic.dead_letter.id
}

output "audit_subscription_id" {
  value = google_pubsub_subscription.audit.id
}
