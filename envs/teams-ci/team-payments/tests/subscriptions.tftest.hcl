mock_provider "google" {}

run "payments_consumes_every_event" {
  command = apply

  assert {
    condition = alltrue([
      for e in ["DEPLOY_COMPLETED", "NIGHTLY_REGRESSION", "CONTRACT_CHANGED"] : strcontains(output.filter, e)
    ])
    error_message = "payments must consume all three event types."
  }

  assert {
    condition     = strcontains(output.filter, "_TEAM == \"payments\"")
    error_message = "payments must only match its own team-scoped events."
  }
}
