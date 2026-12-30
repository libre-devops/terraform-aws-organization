locals {
  region = lookup(var.regions, var.loc, "eu-west-2")
}

# Minimal call: nothing to give. The account that runs this becomes the management account of a new
# organisation with all features, service control policies and resource control policies turned on,
# IAM Identity Center trusted and central root access on.
module "organization" {
  source = "../../"
}
