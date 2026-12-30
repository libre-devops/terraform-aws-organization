# Plan-time tests for the module. The aws provider is mocked, so no credentials and no cloud calls
# are needed:
#   terraform init -backend=false && terraform test

mock_provider "aws" {
  mock_resource "aws_organizations_organization" {
    defaults = {
      id                 = "o-ab12cd34ef"
      arn                = "arn:aws:organizations::111122223333:organization/o-ab12cd34ef"
      master_account_id  = "111122223333"
      master_account_arn = "arn:aws:organizations::111122223333:account/o-ab12cd34ef/111122223333"
      roots = [{
        id           = "r-ab12"
        arn          = "arn:aws:organizations::111122223333:root/o-ab12cd34ef/r-ab12"
        name         = "Root"
        policy_types = []
      }]
    }
  }

  mock_resource "aws_organizations_resource_policy" {
    defaults = {
      arn = "arn:aws:organizations::111122223333:resourcepolicy/o-ab12cd34ef/rp-ab12cd34"
    }
  }
}

# What the module builds when nothing is given.
run "defaults" {
  command = plan

  assert {
    condition     = aws_organizations_organization.this.feature_set == "ALL"
    error_message = "The organisation should have all features."
  }

  assert {
    condition     = aws_organizations_organization.this.enabled_policy_types == toset(["SERVICE_CONTROL_POLICY", "RESOURCE_CONTROL_POLICY"])
    error_message = "Service control policies and resource control policies should be turned on."
  }

  assert {
    condition     = aws_organizations_organization.this.aws_service_access_principals == toset(["iam.amazonaws.com", "sso.amazonaws.com"])
    error_message = "IAM Identity Center and IAM should be trusted."
  }

  assert {
    condition     = aws_iam_organizations_features.this["default"].enabled_features == toset(["RootCredentialsManagement", "RootSessions"])
    error_message = "Central root access should be on, with both features."
  }

  assert {
    condition     = aws_organizations_organization.this.return_organization_only == false
    error_message = "The whole organisation should be read."
  }

  assert {
    condition     = length(aws_organizations_delegated_administrator.this) == 0 && length(aws_organizations_resource_policy.this) == 0
    error_message = "There should be no delegated administrator and no resource policy unless asked for."
  }
}

run "outputs" {
  command = apply

  assert {
    condition     = output.id == "o-ab12cd34ef" && output.root_id == "r-ab12" && output.management_account_id == "111122223333"
    error_message = "id, root_id and management_account_id should come from the organisation."
  }

  assert {
    condition     = output.resource_policy_arn == null && output.delegated_administrators == {}
    error_message = "resource_policy_arn should be null and delegated_administrators empty when there are none."
  }

  assert {
    condition     = output.iam_organizations_features == toset(["RootCredentialsManagement", "RootSessions"])
    error_message = "iam_organizations_features should list the features that are on."
  }
}

run "settings_pass_through" {
  command = plan

  variables {
    enabled_policy_types          = ["SERVICE_CONTROL_POLICY", "TAG_POLICY"]
    aws_service_access_principals = ["iam.amazonaws.com", "sso.amazonaws.com", "tagpolicies.tag.amazonaws.com"]
    return_organization_only      = true
  }

  assert {
    condition     = aws_organizations_organization.this.enabled_policy_types == toset(["SERVICE_CONTROL_POLICY", "TAG_POLICY"])
    error_message = "enabled_policy_types should pass through."
  }

  assert {
    condition     = aws_organizations_organization.this.aws_service_access_principals == toset(["iam.amazonaws.com", "sso.amazonaws.com", "tagpolicies.tag.amazonaws.com"])
    error_message = "aws_service_access_principals should pass through."
  }

  assert {
    condition     = aws_organizations_organization.this.return_organization_only == true
    error_message = "return_organization_only should pass through."
  }
}

run "delegated_administrators_and_resource_policy" {
  command = apply

  variables {
    aws_service_access_principals = ["iam.amazonaws.com", "sso.amazonaws.com", "access-analyzer.amazonaws.com"]
    tags                          = { Environment = "Tst" }

    delegated_administrators = {
      "access-analyzer" = { account_id = "444455556666", service_principal = "access-analyzer.amazonaws.com" }
      "identity-center" = { account_id = "444455556666", service_principal = "sso.amazonaws.com" }
    }

    resource_policy = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Sid\":\"DelegatePolicyReads\",\"Effect\":\"Allow\",\"Principal\":{\"AWS\":\"arn:aws:iam::444455556666:root\"},\"Action\":[\"organizations:DescribePolicy\",\"organizations:ListPolicies\"],\"Resource\":\"*\"}]}"
  }

  assert {
    condition     = aws_organizations_delegated_administrator.this["access-analyzer"].account_id == "444455556666" && aws_organizations_delegated_administrator.this["access-analyzer"].service_principal == "access-analyzer.amazonaws.com"
    error_message = "A delegated administrator's account and service should pass through."
  }

  assert {
    condition     = output.delegated_administrators == { "access-analyzer" = { account_id = "444455556666", service_principal = "access-analyzer.amazonaws.com" }, "identity-center" = { account_id = "444455556666", service_principal = "sso.amazonaws.com" } }
    error_message = "The delegated_administrators output should hold the account and service of each, and nothing else."
  }

  assert {
    condition     = jsondecode(aws_organizations_resource_policy.this["default"].content).Statement[0].Sid == "DelegatePolicyReads" && aws_organizations_resource_policy.this["default"].tags == tomap({ Environment = "Tst" })
    error_message = "The resource policy should be written as given, with the module's tags."
  }

  assert {
    condition     = output.resource_policy_arn == "arn:aws:organizations::111122223333:resourcepolicy/o-ab12cd34ef/rp-ab12cd34"
    error_message = "resource_policy_arn should be the ARN of the policy."
  }
}

run "consolidated_billing_only" {
  command = plan

  variables {
    feature_set                   = "CONSOLIDATED_BILLING"
    enabled_policy_types          = []
    aws_service_access_principals = []
    iam_organizations_features    = []
  }

  expect_failures = [check.all_features, check.service_control_policies_enabled, check.identity_center_trusted, check.central_root_access_on]

  assert {
    condition     = length(aws_iam_organizations_features.this) == 0 && output.iam_organizations_features == null
    error_message = "iam_organizations_features = [] should leave central root access out."
  }

  assert {
    condition     = aws_organizations_organization.this.feature_set == "CONSOLIDATED_BILLING"
    error_message = "feature_set should pass through."
  }
}

run "warns_without_service_control_policies" {
  command = plan

  variables {
    enabled_policy_types = ["RESOURCE_CONTROL_POLICY"]
  }

  expect_failures = [check.service_control_policies_enabled]
}

run "warns_when_identity_center_is_not_trusted" {
  command = plan

  variables {
    aws_service_access_principals = ["iam.amazonaws.com"]
  }

  expect_failures = [check.identity_center_trusted]
}

run "refuses_a_feature_set_aws_does_not_have" {
  command = plan

  variables {
    feature_set = "BILLING"
  }

  expect_failures = [var.feature_set]
}

run "refuses_policy_types_with_consolidated_billing" {
  command = plan

  variables {
    feature_set                   = "CONSOLIDATED_BILLING"
    aws_service_access_principals = []
    iam_organizations_features    = []
  }

  expect_failures = [var.enabled_policy_types, check.all_features, check.identity_center_trusted, check.central_root_access_on]
}

run "refuses_trusted_services_with_consolidated_billing" {
  command = plan

  variables {
    feature_set          = "CONSOLIDATED_BILLING"
    enabled_policy_types = []
  }

  expect_failures = [var.aws_service_access_principals, check.all_features, check.service_control_policies_enabled]
}

run "refuses_a_policy_type_named_twice" {
  command = plan

  variables {
    enabled_policy_types = ["SERVICE_CONTROL_POLICY", "SERVICE_CONTROL_POLICY"]
  }

  expect_failures = [var.enabled_policy_types]
}

run "refuses_something_that_is_not_a_service_principal" {
  command = plan

  variables {
    aws_service_access_principals = ["iam.amazonaws.com", "sso.amazonaws.com", "AWS SSO"]
  }

  expect_failures = [var.aws_service_access_principals]
}

run "refuses_a_delegated_administrator_for_a_service_that_is_not_trusted" {
  command = plan

  variables {
    delegated_administrators = {
      "access-analyzer" = { account_id = "444455556666", service_principal = "access-analyzer.amazonaws.com" }
    }
  }

  expect_failures = [var.delegated_administrators]
}

run "refuses_a_delegated_administrator_that_is_not_an_account_id" {
  command = plan

  variables {
    delegated_administrators = {
      "identity-center" = { account_id = "security", service_principal = "sso.amazonaws.com" }
    }
  }

  expect_failures = [var.delegated_administrators]
}

run "refuses_a_resource_policy_that_is_not_json" {
  command = plan

  variables {
    resource_policy = "Allow everything"
  }

  expect_failures = [var.resource_policy]
}

run "warns_when_central_root_access_is_off" {
  command = plan

  variables {
    iam_organizations_features = []
  }

  expect_failures = [check.central_root_access_on]

  assert {
    condition     = length(aws_iam_organizations_features.this) == 0
    error_message = "iam_organizations_features = [] should build no features resource."
  }
}

run "warns_when_only_one_root_access_feature_is_on" {
  command = plan

  variables {
    iam_organizations_features = ["RootSessions"]
  }

  expect_failures = [check.central_root_access_on]

  assert {
    condition     = aws_iam_organizations_features.this["default"].enabled_features == toset(["RootSessions"])
    error_message = "iam_organizations_features should pass through."
  }
}

run "refuses_central_root_access_when_iam_is_not_trusted" {
  command = plan

  variables {
    aws_service_access_principals = ["sso.amazonaws.com"]
  }

  expect_failures = [var.iam_organizations_features]
}
