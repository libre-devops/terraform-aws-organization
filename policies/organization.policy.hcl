# The secure defaults of this module's organisation. In an HCP Terraform or Terraform Enterprise policy set they
# check every organisation in a plan, whichever module or resource block it comes from.
policy {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.29.0, < 7.0.0"
    }
  }
}

resource_policy "aws_organizations_organization" "all_features" {
  enforcement_level = "advisory"

  enforce {
    # The provider uses ALL when the argument is left out.
    condition     = attrs.feature_set != null ? attrs.feature_set == "ALL" : true
    error_message = "Set feature_set to ALL, so that the organisation can use policies, trusted services and IAM Identity Center. CONSOLIDATED_BILLING only shares a bill."
  }
}

resource_policy "aws_organizations_organization" "service_control_policies_enabled" {
  enforcement_level = "advisory"

  enforce {
    # No list means no policy type is turned on.
    condition     = attrs.enabled_policy_types != null ? core::contains(core::toset(attrs.enabled_policy_types), "SERVICE_CONTROL_POLICY") : false
    error_message = "Add SERVICE_CONTROL_POLICY to enabled_policy_types, so that service control policies can limit what the member accounts do."
  }
}
