# check blocks run after every plan and apply and emit a warning (without blocking) when an
# invariant is violated. They are the place to enforce module-wide consistency.

# Consolidated billing alone shares a bill and nothing else.
check "all_features" {
  assert {
    condition     = var.feature_set == "ALL"
    error_message = "feature_set = CONSOLIDATED_BILLING gives an organisation with no policies and no trusted services, which IAM Identity Center cannot use."
  }
}

# Without the type, no service control policy can be attached anywhere.
check "service_control_policies_enabled" {
  assert {
    condition     = contains(var.enabled_policy_types, "SERVICE_CONTROL_POLICY")
    error_message = "enabled_policy_types has no SERVICE_CONTROL_POLICY, so nothing limits what the member accounts can do, and any service control policy that is attached now is detached."
  }
}

# The list is the whole truth, so leaving this out turns it off for an organisation that uses it.
check "identity_center_trusted" {
  assert {
    condition     = contains(var.aws_service_access_principals, "sso.amazonaws.com")
    error_message = "aws_service_access_principals has no sso.amazonaws.com. If IAM Identity Center is enabled, the next apply turns its trusted access off and people can no longer sign in through it."
  }
}
