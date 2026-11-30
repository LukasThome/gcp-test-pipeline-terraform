variable "project_id" {
  description = "Project where the team's triggers live (the teams CI project)."
  type        = string
}

variable "team" {
  description = "Team slug. Must match the team tag used in the Nx workspace (team:<slug>)."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,23}$", var.team))
    error_message = "team must be 2-24 chars of lowercase letters, digits and dashes (it becomes part of a service account id)."
  }

  validation {
    condition     = var.team != "all"
    error_message = "\"all\" is reserved for broadcast events and cannot be a team name."
  }
}

variable "event_types" {
  description = "Event types from the shared topic this team consumes."
  type        = list(string)

  validation {
    condition     = length(var.event_types) > 0
    error_message = "A team trigger must consume at least one event type."
  }

  validation {
    condition = alltrue([
      for e in var.event_types : contains(["DEPLOY_COMPLETED", "NIGHTLY_REGRESSION", "CONTRACT_CHANGED"], e)
    ])
    error_message = "event_types must be values of the EventType enum in contracts/staging-event.avsc."
  }

  validation {
    condition     = length(distinct(var.event_types)) == length(var.event_types)
    error_message = "event_types must not contain duplicates."
  }
}

variable "topic_id" {
  description = "Full id of the shared topic, which lives in another project."
  type        = string

  validation {
    condition     = can(regex("^projects/[a-z][a-z0-9-]{4,28}[a-z0-9]/topics/[a-zA-Z][a-zA-Z0-9-_.~+%]{2,254}$", var.topic_id))
    error_message = "topic_id must be a full id: projects/<project>/topics/<name>."
  }
}

variable "repo_uri" {
  description = "Repository that holds the Nx workspace and the build config."
  type        = string

  validation {
    condition     = can(regex("^https://github\\.com/[^/]+/[^/]+$", var.repo_uri))
    error_message = "repo_uri must be a GitHub repository URL (https://github.com/<owner>/<repo>)."
  }
}

variable "repo_ref" {
  description = "Git ref the tests run against."
  type        = string
  default     = "refs/heads/main"

  validation {
    condition     = startswith(var.repo_ref, "refs/")
    error_message = "repo_ref must start with refs/ (e.g. refs/heads/main)."
  }
}

variable "build_config_path" {
  description = "Path to the Cloud Build config inside the repository."
  type        = string
  default     = "pipelines/team-tests.yaml"
}

variable "location" {
  description = "Cloud Build region."
  type        = string
  default     = "us-central1"
}
