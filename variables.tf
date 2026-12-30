variable "aws_service_access_principals" {
  description = <<-EOT
    AWS services trusted to work across the organisation, as service principals. The list is the
    whole truth: a trusted service that is not in it is turned off at the next apply.

    The default trusts two services. IAM Identity Center (sso.amazonaws.com) is how people sign in
    to the organisation's accounts. Enabling it in the console turns this on by itself, so leaving
    it out of the list would turn it off again and break sign-in. IAM (iam.amazonaws.com) is what
    iam_organizations_features needs.

    AWS advises turning a service's trusted access on from that service's own console or commands,
    which may create what the service needs. Add the service here afterwards so that it stays on.
  EOT
  type        = list(string)
  default     = ["iam.amazonaws.com", "sso.amazonaws.com"]
  nullable    = false

  validation {
    condition     = alltrue([for principal in var.aws_service_access_principals : can(regex("^[a-z0-9][a-z0-9.-]*\\.amazonaws\\.com(\\.cn)?$", principal))])
    error_message = "Each entry of aws_service_access_principals must be a service principal such as sso.amazonaws.com."
  }

  validation {
    condition     = length(var.aws_service_access_principals) == length(distinct(var.aws_service_access_principals))
    error_message = "aws_service_access_principals names a service twice."
  }

  validation {
    condition     = var.feature_set == "ALL" || length(var.aws_service_access_principals) == 0
    error_message = "An organisation with feature_set = CONSOLIDATED_BILLING cannot trust services: set aws_service_access_principals = []."
  }
}

variable "delegated_administrators" {
  description = <<-EOT
    Member accounts that administer an AWS service for the whole organisation, keyed by a label of
    your choice. Each takes the account_id of a member account and the service_principal of a
    service that is in aws_service_access_principals. The management account cannot be its own
    delegated administrator.
  EOT
  type = map(object({
    account_id        = string
    service_principal = string
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for d in values(var.delegated_administrators) : can(regex("^[0-9]{12}$", d.account_id))])
    error_message = "A delegated administrator's account_id must be the 12 digits of an account id."
  }

  validation {
    condition     = alltrue([for d in values(var.delegated_administrators) : contains(var.aws_service_access_principals, d.service_principal)])
    error_message = "A delegated administrator's service_principal must be in aws_service_access_principals: the organisation has to trust the service first."
  }
}

variable "enabled_policy_types" {
  description = <<-EOT
    Policy types turned on in the organisation's root. The list is the whole truth: a type that is
    not in it is turned off at the next apply, which detaches its policies.

    The default turns on service control policies and resource control policies, the two that set
    the most that anyone can do in or to the member accounts. Turning a type on changes nothing by
    itself: AWS attaches a policy that allows everything, and limits come from the policies you
    attach. Other types include TAG_POLICY, BACKUP_POLICY and AISERVICES_OPT_OUT_POLICY; some need
    their service in aws_service_access_principals first.
  EOT
  type        = list(string)
  default     = ["SERVICE_CONTROL_POLICY", "RESOURCE_CONTROL_POLICY"]
  nullable    = false

  validation {
    condition     = length(var.enabled_policy_types) == length(distinct(var.enabled_policy_types))
    error_message = "enabled_policy_types names a policy type twice."
  }

  validation {
    condition     = var.feature_set == "ALL" || length(var.enabled_policy_types) == 0
    error_message = "An organisation with feature_set = CONSOLIDATED_BILLING has no policies: set enabled_policy_types = []."
  }
}

variable "feature_set" {
  description = "ALL, for an organisation that can use policies, trusted services and IAM Identity Center, or CONSOLIDATED_BILLING for one that only shares a bill."
  type        = string
  default     = "ALL"
  nullable    = false

  validation {
    condition     = contains(["ALL", "CONSOLIDATED_BILLING"], var.feature_set)
    error_message = "feature_set must be ALL or CONSOLIDATED_BILLING."
  }
}

variable "iam_organizations_features" {
  description = <<-EOT
    Central root access for the member accounts, as the IAM features to turn on. Both are on by
    default, and [] turns both off.

    RootCredentialsManagement lets the management account delete the root user credentials of a
    member account, and new member accounts are created with none. RootSessions lets it do the few
    root-only tasks in a member account with a short session instead. Neither changes an account
    that exists already.

    They need iam.amazonaws.com in aws_service_access_principals.
  EOT
  type        = list(string)
  default     = ["RootCredentialsManagement", "RootSessions"]
  nullable    = false

  validation {
    condition     = length(var.iam_organizations_features) == 0 || contains(var.aws_service_access_principals, "iam.amazonaws.com")
    error_message = "iam_organizations_features needs iam.amazonaws.com in aws_service_access_principals: the organisation has to trust IAM first. Set iam_organizations_features = [] to do without central root access."
  }
}

variable "resource_policy" {
  description = "The organisation's resource policy as a JSON string (use jsonencode), which lets member accounts manage the organisation's policies. Unset means none."
  type        = string
  default     = null

  validation {
    condition     = var.resource_policy == null ? true : can(jsondecode(var.resource_policy))
    error_message = "resource_policy must be a JSON string (use jsonencode)."
  }
}

variable "return_organization_only" {
  description = "Read only the organisation itself and skip its accounts, roots and trusted services, for an organisation with so many accounts that reading them is throttled. The root_id and roots outputs are then empty, and both lists stop being checked against AWS."
  type        = bool
  default     = false
  nullable    = false
}

variable "tags" {
  description = "Tags for the resource policy, the only resource here that takes them. An organisation has no tags of its own."
  type        = map(string)
  default     = {}
  nullable    = false
}
