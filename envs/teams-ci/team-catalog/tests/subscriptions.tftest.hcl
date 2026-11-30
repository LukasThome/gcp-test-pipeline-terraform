mock_provider "google" {}

run "catalog_reacts_to_deploys_and_the_nightly_but_not_contract_changes" {
  command = apply

  assert {
    condition     = strcontains(output.filter, "NIGHTLY_REGRESSION")
    error_message = "catalog opted into the nightly regression."
  }

  assert {
    condition     = !strcontains(output.filter, "CONTRACT_CHANGED")
    error_message = "catalog does not consume contract changes."
  }
}
