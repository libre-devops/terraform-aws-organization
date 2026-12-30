locals {
  region = lookup(var.regions, var.loc, "eu-west-2")
}

# Complete call: a third policy type, and the service that reports on it trusted beside IAM and
# IAM Identity Center. Both lists are the whole truth, so each names everything that should stay on.
# delegated_administrators and resource_policy both name a member account, which a new
# organisation does not have, so they are not set here.
module "organization" {
  source = "../../"

  feature_set = "ALL"

  enabled_policy_types = [
    "SERVICE_CONTROL_POLICY",
    "RESOURCE_CONTROL_POLICY",
    "TAG_POLICY",
  ]

  aws_service_access_principals = [
    "iam.amazonaws.com",
    "sso.amazonaws.com",
    "tagpolicies.tag.amazonaws.com",
  ]

  iam_organizations_features = ["RootCredentialsManagement", "RootSessions"]
}
