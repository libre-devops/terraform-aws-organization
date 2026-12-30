output "id" {
  description = "Id of the organisation."
  value       = module.organization.id
}

output "root_id" {
  description = "Id of the organisation's root."
  value       = module.organization.root_id
}
