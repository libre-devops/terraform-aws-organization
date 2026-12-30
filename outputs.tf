output "arn" {
  description = "ARN of the organisation."
  value       = aws_organizations_organization.this.arn
}

output "aws_service_access_principals" {
  description = "The AWS services the organisation trusts."
  value       = aws_organizations_organization.this.aws_service_access_principals
}

output "delegated_administrators" {
  description = "Map of label to the account and service of each delegated administrator. Account names and email addresses are left out."
  value = {
    for k, v in aws_organizations_delegated_administrator.this : k => {
      account_id        = v.account_id
      service_principal = v.service_principal
    }
  }
}

output "enabled_policy_types" {
  description = "The policy types turned on in the root."
  value       = aws_organizations_organization.this.enabled_policy_types
}

output "feature_set" {
  description = "ALL or CONSOLIDATED_BILLING."
  value       = aws_organizations_organization.this.feature_set
}

output "iam_organizations_features" {
  description = "The central root access features that are on."
  value       = one([for features in aws_iam_organizations_features.this : features.enabled_features])
}

output "id" {
  description = "Id of the organisation (o-...)."
  value       = aws_organizations_organization.this.id
}

output "management_account_arn" {
  description = "ARN of the management account."
  value       = aws_organizations_organization.this.master_account_arn
}

output "management_account_id" {
  description = "Account id of the management account."
  value       = aws_organizations_organization.this.master_account_id
}

output "organization" {
  description = "The full aws_organizations_organization resource. Sensitive: it holds the name and email address of every account."
  value       = aws_organizations_organization.this
  sensitive   = true
}

output "resource_policy_arn" {
  description = "ARN of the organisation's resource policy, or null when there is none."
  value       = one([for policy in aws_organizations_resource_policy.this : policy.arn])
}

output "root_id" {
  description = "Id of the organisation's root (r-...): the parent of the first level of organizational units and the widest target of a policy. Null with return_organization_only."
  value       = try(aws_organizations_organization.this.roots[0].id, null)
}

output "roots" {
  description = "The organisation's roots: id, ARN, name and the state of each policy type."
  value       = aws_organizations_organization.this.roots
}
