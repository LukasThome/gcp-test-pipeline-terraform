mock_provider "google" {}

run "checkout_reacts_to_deploys_and_contract_changes_but_not_the_nightly" {
  command = apply

  assert {
    condition     = strcontains(output.filter, "_EVENT_TYPE == \"CONTRACT_CHANGED\"")
    error_message = "checkout must run when a contract changes."
  }

  assert {
    condition     = !strcontains(output.filter, "NIGHTLY_REGRESSION")
    error_message = "checkout has no nightly suite and must not run on the broadcast."
  }
}
