output "aws_service_access_principals" {
  description = "The AWS services the organisation trusts."
  value       = module.organization.aws_service_access_principals
}

output "enabled_policy_types" {
  description = "The policy types turned on in the root."
  value       = module.organization.enabled_policy_types
}

output "id" {
  description = "Id of the organisation."
  value       = module.organization.id
}

output "root_id" {
  description = "Id of the organisation's root."
  value       = module.organization.root_id
}
