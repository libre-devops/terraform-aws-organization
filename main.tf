# The AWS Organizations organisation of the account that runs this, which becomes its management
# account. An account is in one organisation at most, so there is one of these and it has no name.
resource "aws_organizations_organization" "this" {
  feature_set = var.feature_set

  # Both lists are the whole truth: a policy type or a trusted service that is not listed is
  # turned off at the next apply.
  enabled_policy_types          = var.enabled_policy_types
  aws_service_access_principals = var.aws_service_access_principals

  return_organization_only = var.return_organization_only
}

# Central root access: member accounts need no root user credentials, and the management account
# does the few root-only tasks with a short session.
resource "aws_iam_organizations_features" "this" {
  for_each = length(var.iam_organizations_features) > 0 ? { default = var.iam_organizations_features } : {}

  enabled_features = each.value

  # IAM has to be trusted by the organisation first.
  depends_on = [aws_organizations_organization.this]
}

# A member account that may administer one AWS service for the whole organisation.
resource "aws_organizations_delegated_administrator" "this" {
  for_each = var.delegated_administrators

  account_id        = each.value.account_id
  service_principal = each.value.service_principal

  # The service has to be trusted by the organisation first.
  depends_on = [aws_organizations_organization.this]
}

# The organisation's own resource policy, which lets member accounts manage policies.
resource "aws_organizations_resource_policy" "this" {
  for_each = var.resource_policy == null ? {} : { default = var.resource_policy }

  content = each.value
  tags    = var.tags

  depends_on = [aws_organizations_organization.this]
}
