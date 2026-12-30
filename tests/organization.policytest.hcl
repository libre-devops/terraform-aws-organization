policytest {
  targets = ["organization.policy.hcl"]
}

# What the module builds when nothing is given.
resource "aws_organizations_organization" "module_defaults" {
  attrs = {
    feature_set          = "ALL"
    enabled_policy_types = ["SERVICE_CONTROL_POLICY", "RESOURCE_CONTROL_POLICY"]
  }
}

# The provider uses ALL when feature_set is left out.
resource "aws_organizations_organization" "feature_set_left_out" {
  attrs = {
    feature_set          = null
    enabled_policy_types = ["SERVICE_CONTROL_POLICY"]
  }
}

# Only the feature set is wrong here, so this fails on all_features alone.
resource "aws_organizations_organization" "consolidated_billing" {
  expect_failure = true
  attrs = {
    feature_set          = "CONSOLIDATED_BILLING"
    enabled_policy_types = ["SERVICE_CONTROL_POLICY"]
  }
}

resource "aws_organizations_organization" "no_service_control_policies" {
  expect_failure = true
  attrs = {
    feature_set          = "ALL"
    enabled_policy_types = ["TAG_POLICY"]
  }
}

resource "aws_organizations_organization" "no_policy_types" {
  expect_failure = true
  attrs = {
    feature_set          = "ALL"
    enabled_policy_types = []
  }
}

# No policy type is turned on when the list is left out.
resource "aws_organizations_organization" "policy_types_left_out" {
  expect_failure = true
  attrs = {
    feature_set          = "ALL"
    enabled_policy_types = null
  }
}

resource "aws_iam_organizations_features" "module_defaults" {
  attrs = {
    enabled_features = ["RootCredentialsManagement", "RootSessions"]
  }
}

resource "aws_iam_organizations_features" "no_credentials_management" {
  expect_failure = true
  attrs = {
    enabled_features = ["RootSessions"]
  }
}

resource "aws_iam_organizations_features" "no_root_sessions" {
  expect_failure = true
  attrs = {
    enabled_features = ["RootCredentialsManagement"]
  }
}
