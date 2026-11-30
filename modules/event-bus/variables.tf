variable "project_id" {
  description = "Project that owns the shared topic (the shared staging project)."
  type        = string
}

variable "topic_name" {
  description = "Name of the shared event topic."
  type        = string
  default     = "staging-events"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,60}$", var.topic_name))
    error_message = "topic_name must be lowercase letters, digits and dashes, starting with a letter."
  }
}

variable "schema_definition" {
  description = "Avro schema (JSON) enforced on every published message."
  type        = string

  validation {
    condition     = can(jsondecode(var.schema_definition).fields)
    error_message = "schema_definition must be an Avro record schema in JSON."
  }
}

variable "publishers" {
  description = "Principals allowed to publish, keyed by a static name (e.g. { deploy = \"serviceAccount:...\" })."
  type        = map(string)

  validation {
    condition     = length(var.publishers) > 0
    error_message = "At least one publisher is required, otherwise nothing ever reaches the teams."
  }

  validation {
    condition     = alltrue([for m in values(var.publishers) : can(regex("^serviceAccount:", m))])
    error_message = "Only service accounts may publish; people and groups must go through the pipeline."
  }
}

variable "consumers" {
  description = "Principals allowed to attach subscriptions, keyed by a static name (e.g. the Cloud Build agent of the teams project)."
  type        = map(string)
  default     = {}
}

variable "message_retention" {
  description = "How long the topic and audit subscription keep messages."
  type        = string
  default     = "604800s"
}

variable "max_delivery_attempts" {
  description = "Delivery attempts before a message on the audit subscription goes to the DLQ."
  type        = number
  default     = 5

  validation {
    condition     = var.max_delivery_attempts >= 5 && var.max_delivery_attempts <= 100
    error_message = "Pub/Sub accepts between 5 and 100 delivery attempts."
  }
}

variable "labels" {
  description = "Labels applied to every resource."
  type        = map(string)
  default     = {}
}
