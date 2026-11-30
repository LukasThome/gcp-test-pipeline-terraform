variable "project_id" {
  type = string
}

variable "region" {
  type    = string
  default = "us-central1"
}

variable "topic_id" {
  description = "Full id of the shared topic."
  type        = string
}

variable "schedule" {
  description = "Cron schedule for the nightly regression."
  type        = string
  default     = "0 3 * * 1-5"

  validation {
    condition     = length(split(" ", trimspace(var.schedule))) == 5
    error_message = "schedule must be a 5-field cron expression."
  }
}

variable "time_zone" {
  type    = string
  default = "Etc/UTC"
}
