terraform {
  required_version = ">= 1.17.0, < 2.0.0"

  required_providers {
    aws = {
      source = "hashicorp/aws"
      # return_organization_only came in 6.29.0.
      version = ">= 6.29.0, < 7.0.0"
    }
  }
}
