variable "project_id" {
  description = "Teams CI project id."
  type        = string
  default     = "acme-teams-ci"
}

variable "shared_topic_id" {
  description = "Output topic_id of envs/shared-staging."
  type        = string
  default     = "projects/acme-shared-staging/topics/staging-events"
}

variable "repo_uri" {
  type    = string
  default = "https://github.com/LukasThome/gcp-test-pipeline-terraform"
}
