variable "project_id" {
  description = "Shared staging project id."
  type        = string
  default     = "acme-shared-staging"
}

variable "project_number" {
  description = "Shared staging project number (for the Cloud Scheduler service agent)."
  type        = string
  default     = "111111111111"
}

variable "teams_ci_project_number" {
  description = "Project number of the teams CI project, whose Cloud Build agent consumes the topic."
  type        = string
  default     = "222222222222"

  validation {
    condition     = can(regex("^[0-9]{6,20}$", var.teams_ci_project_number))
    error_message = "teams_ci_project_number must be a numeric project number, not a project id."
  }
}

variable "region" {
  type    = string
  default = "us-central1"
}
