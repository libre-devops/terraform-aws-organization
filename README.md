<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform AWS Organization

The AWS Organizations organisation of an account, with its policy types and trusted services.

[![CI](https://github.com/libre-devops/terraform-aws-organization/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-aws-organization/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-aws-organization?sort=semver&label=release)](https://github.com/libre-devops/terraform-aws-organization/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-aws-organization)](./LICENSE)

---

## Overview

An AWS account stands alone until it creates or joins an organisation. This module creates one: the
account that runs it becomes the management account, and other accounts can then be created in the
organisation or invited to it. An account is in one organisation at most, so the module builds one
organisation and has no map of them.

| Setting | Default | Why |
|---------|---------|-----|
| `feature_set` | `ALL` | Policies, trusted services and IAM Identity Center all need it. `CONSOLIDATED_BILLING` only shares a bill. |
| `enabled_policy_types` | service control policies and resource control policies | The two types that set the most anyone can do in, or to, the member accounts. Turning a type on limits nothing until a policy is attached. |
| `aws_service_access_principals` | `iam.amazonaws.com`, `sso.amazonaws.com` | IAM Identity Center is how people sign in to the accounts. It turns its own trusted access on when it is enabled, and a list without it would turn it off again. IAM is what central root access needs. |
| `iam_organizations_features` | `RootCredentialsManagement`, `RootSessions` | [Central root access](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_root-enable-root-access.html): new member accounts are created with no root user credentials, the management account can delete the ones that exist, and it does the few root-only tasks with a short session. Nothing changes in an account that exists already. |

Both lists are the whole truth. A policy type or a trusted service that is not listed is turned off
at the next apply, so a service that was trusted from its own console has to be added here to stay.
The module warns at plan when one of the four defaults is off.

`delegated_administrators` names member accounts that run one service for the whole organisation,
and `resource_policy` is the organisation's own policy, which lets member accounts manage its
policies.

The outputs are `id`, `arn`, `root_id` (the parent of the first organizational units and the widest
target of a policy), `roots`, `management_account_id`, `management_account_arn`, the two lists,
`iam_organizations_features`, and `organization`, which is sensitive because it holds the name and
email address of every account.

### What it changes

- AWS sends a verification email to the address of the management account. Accounts cannot be
  invited until it is confirmed.
- Service control policies never limit the management account, so keep workloads out of it.
- IAM Identity Center is not enabled by this module. Its organisation instance is turned on once in
  the console, from the management account.
- AWS Organizations costs nothing. See the
  [AWS Organizations FAQs](https://aws.amazon.com/organizations/faqs/).

### Deleting

`terraform destroy` deletes the organisation, which AWS allows only when it has no member accounts.
The management account goes back to standing alone. An organisation instance of IAM Identity Center
is deleted with it, for good.

### Trying it

There is no live test of this module in CI, because the examples create the organisation of the
account they run in. Apply an example by hand, signed in to an account that is in no organisation:

```bash
cd examples/minimal
cp backend_override.tf.example backend_override.tf
terraform init
terraform apply
terraform destroy
```

Keep the output to yourself: a plan to destroy an organisation prints the email address of every
account in it.

## Azure equivalent

| Azure | AWS | Notes |
|-------|-----|-------|
| Microsoft Entra tenant and its root management group | AWS Organizations organisation and its root | A tenant is there before the first subscription. An AWS account stands alone until it creates an organisation, and then becomes its management account. |
| Azure billing account | Consolidated billing | One bill for every account in the organisation. It comes with the organisation. |
| Azure management groups | Organizational units | Not in this module. See [terraform-aws-organizational-unit](https://github.com/libre-devops/terraform-aws-organizational-unit). |
| Azure Policy | Service control policies and resource control policies | This module turns the policy types on. The policies are in [terraform-aws-organizations-policy](https://github.com/libre-devops/terraform-aws-organizations-policy). |
| Azure subscriptions | AWS accounts | Not in this module. |
| Microsoft Entra ID sign-in | IAM Identity Center | Not in this module, which only keeps it trusted. |
| None | Delegated administrator | A member account that runs one AWS service for the whole organisation. |
| None | Central root access (AWS IAM) | An AWS account has a root user. A subscription has none: its owners are Microsoft Entra ID identities. |

## Usage

```hcl
module "organization" {
  source  = "libre-devops/organization/aws"
  version = "~> 6.0"
}

# The root's id is what the first organizational units and the widest policies take.
module "ou" {
  source  = "libre-devops/organizational-unit/aws"
  version = "~> 6.0"

  parent_id = module.organization.root_id

  organizational_units = {
    "Workloads" = {}
  }
}
```

A service that was trusted from its own console is added to the list so that it stays trusted:

```hcl
module "organization" {
  source  = "libre-devops/organization/aws"
  version = "~> 6.0"

  aws_service_access_principals = [
    "iam.amazonaws.com",
    "sso.amazonaws.com",
    "tagpolicies.tag.amazonaws.com",
  ]

  enabled_policy_types = [
    "SERVICE_CONTROL_POLICY",
    "RESOURCE_CONTROL_POLICY",
    "TAG_POLICY",
  ]
}
```

## Examples

- [`examples/minimal`](./examples/minimal) - an organisation with the defaults.
- [`examples/complete`](./examples/complete) - a third policy type and a third trusted service.

## Terraform policy

[`policies`](./policies) holds [Terraform policies](https://developer.hashicorp.com/terraform/policy) for
the resources this module manages. In an HCP Terraform or Terraform Enterprise policy set they check
every plan, whichever module or resource block a resource comes from.

| Policy | Resource | What it asks for |
|--------|----------|------------------|
| `all_features` | `aws_organizations_organization` | Set `feature_set` to `ALL`, so that the organisation can use policies, trusted services and IAM Identity Center. |
| `service_control_policies_enabled` | `aws_organizations_organization` | Add `SERVICE_CONTROL_POLICY` to `enabled_policy_types`, so that service control policies can limit what the member accounts do. |
| `central_root_access_on` | `aws_iam_organizations_features` | Set `enabled_features` to `RootCredentialsManagement` and `RootSessions`, so that member accounts need no root user credentials. |

They warn and never stop a run, and the module works the same without them. To use them, copy the
folder at a release tag into the repository behind your policy set, and raise `enforcement_level` on
the ones that should stop a run. They need Terraform 1.17 or later. `just policy` checks them with
[`tfpolicy`](https://developer.hashicorp.com/terraform/policy/install), and the
[Terraform policy standards](https://libredevops.org/docs/documents/terraform-policy-standards) say how
they are written.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module (the same engine the `libre-devops/terraform-aws` action runs in CI). Install
just with `brew install just`, or `uv tool add rust-just` then `uv run just <recipe>`.

Run `just` to list recipes: `just update-ldo-pwsh` (install or force-update LibreDevOpsHelpers from
PSGallery), `just validate`, `just scan` (Trivy only), `just pwsh-analyze` (PSScriptAnalyzer only),
`just schema-coverage` (every provider argument and block exposed; needs uv), `just plan`,
`just apply`, `just destroy`, `just e2e`, `just test`, `just policy` (the Terraform policies and
their tests; needs tfpolicy), and `just docs` (the plan/apply/destroy
recipes mirror the action; `just e2e` applies an example then always destroys it, defaulting to
`minimal`, so nothing is left running). Releasing is also `just`:
`just increment-release [patch|minor|major]` bumps, tags, and publishes a GitHub release, and the
Terraform Registry picks up the tag.

## Security scan exceptions

This module is scanned with [Trivy](https://github.com/aquasecurity/trivy); HIGH and CRITICAL
findings fail the build. Any waiver is a deliberate, reviewed decision, never a way to quiet a
finding that should be fixed. Waivers live in [`.trivyignore.yaml`](./.trivyignore.yaml) (the
machine-applied source of truth, passed to Trivy with `--ignorefile`) and are mirrored in the table
below so the reason is auditable.

| Trivy ID | Resource | Finding | Justification |
|----------|----------|---------|---------------|
| _None_   |          |         |               |

To add an exception: add an entry to `.trivyignore.yaml` (`id`, optional `paths` to scope it, and a
`statement` recording why), then add a matching row here. Both the file and this table are reviewed
in the pull request.

## Reference

The Requirements, Providers, Inputs, Outputs, and Resources below are generated by `terraform-docs`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.29.0, < 7.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.29.0, < 7.0.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_iam_organizations_features.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_organizations_features) | resource |
| [aws_organizations_delegated_administrator.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_delegated_administrator) | resource |
| [aws_organizations_organization.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_organization) | resource |
| [aws_organizations_resource_policy.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_resource_policy) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_aws_service_access_principals"></a> [aws\_service\_access\_principals](#input\_aws\_service\_access\_principals) | AWS services trusted to work across the organisation, as service principals. The list is the<br/>whole truth: a trusted service that is not in it is turned off at the next apply.<br/><br/>The default trusts two services. IAM Identity Center (sso.amazonaws.com) is how people sign in<br/>to the organisation's accounts. Enabling it in the console turns this on by itself, so leaving<br/>it out of the list would turn it off again and break sign-in. IAM (iam.amazonaws.com) is what<br/>iam\_organizations\_features needs.<br/><br/>AWS advises turning a service's trusted access on from that service's own console or commands,<br/>which may create what the service needs. Add the service here afterwards so that it stays on. | `list(string)` | <pre>[<br/>  "iam.amazonaws.com",<br/>  "sso.amazonaws.com"<br/>]</pre> | no |
| <a name="input_delegated_administrators"></a> [delegated\_administrators](#input\_delegated\_administrators) | Member accounts that administer an AWS service for the whole organisation, keyed by a label of<br/>your choice. Each takes the account\_id of a member account and the service\_principal of a<br/>service that is in aws\_service\_access\_principals. The management account cannot be its own<br/>delegated administrator. | <pre>map(object({<br/>    account_id        = string<br/>    service_principal = string<br/>  }))</pre> | `{}` | no |
| <a name="input_enabled_policy_types"></a> [enabled\_policy\_types](#input\_enabled\_policy\_types) | Policy types turned on in the organisation's root. The list is the whole truth: a type that is<br/>not in it is turned off at the next apply, which detaches its policies.<br/><br/>The default turns on service control policies and resource control policies, the two that set<br/>the most that anyone can do in or to the member accounts. Turning a type on changes nothing by<br/>itself: AWS attaches a policy that allows everything, and limits come from the policies you<br/>attach. Other types include TAG\_POLICY, BACKUP\_POLICY and AISERVICES\_OPT\_OUT\_POLICY; some need<br/>their service in aws\_service\_access\_principals first. | `list(string)` | <pre>[<br/>  "SERVICE_CONTROL_POLICY",<br/>  "RESOURCE_CONTROL_POLICY"<br/>]</pre> | no |
| <a name="input_feature_set"></a> [feature\_set](#input\_feature\_set) | ALL, for an organisation that can use policies, trusted services and IAM Identity Center, or CONSOLIDATED\_BILLING for one that only shares a bill. | `string` | `"ALL"` | no |
| <a name="input_iam_organizations_features"></a> [iam\_organizations\_features](#input\_iam\_organizations\_features) | Central root access for the member accounts, as the IAM features to turn on. Both are on by<br/>default, and [] turns both off.<br/><br/>RootCredentialsManagement lets the management account delete the root user credentials of a<br/>member account, and new member accounts are created with none. RootSessions lets it do the few<br/>root-only tasks in a member account with a short session instead. Neither changes an account<br/>that exists already.<br/><br/>They need iam.amazonaws.com in aws\_service\_access\_principals. | `list(string)` | <pre>[<br/>  "RootCredentialsManagement",<br/>  "RootSessions"<br/>]</pre> | no |
| <a name="input_resource_policy"></a> [resource\_policy](#input\_resource\_policy) | The organisation's resource policy as a JSON string (use jsonencode), which lets member accounts manage the organisation's policies. Unset means none. | `string` | `null` | no |
| <a name="input_return_organization_only"></a> [return\_organization\_only](#input\_return\_organization\_only) | Read only the organisation itself and skip its accounts, roots and trusted services, for an organisation with so many accounts that reading them is throttled. The root\_id and roots outputs are then empty, and both lists stop being checked against AWS. | `bool` | `false` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags for the resource policy, the only resource here that takes them. An organisation has no tags of its own. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_arn"></a> [arn](#output\_arn) | ARN of the organisation. |
| <a name="output_aws_service_access_principals"></a> [aws\_service\_access\_principals](#output\_aws\_service\_access\_principals) | The AWS services the organisation trusts. |
| <a name="output_delegated_administrators"></a> [delegated\_administrators](#output\_delegated\_administrators) | Map of label to the account and service of each delegated administrator. Account names and email addresses are left out. |
| <a name="output_enabled_policy_types"></a> [enabled\_policy\_types](#output\_enabled\_policy\_types) | The policy types turned on in the root. |
| <a name="output_feature_set"></a> [feature\_set](#output\_feature\_set) | ALL or CONSOLIDATED\_BILLING. |
| <a name="output_iam_organizations_features"></a> [iam\_organizations\_features](#output\_iam\_organizations\_features) | The central root access features that are on. |
| <a name="output_id"></a> [id](#output\_id) | Id of the organisation (o-...). |
| <a name="output_management_account_arn"></a> [management\_account\_arn](#output\_management\_account\_arn) | ARN of the management account. |
| <a name="output_management_account_id"></a> [management\_account\_id](#output\_management\_account\_id) | Account id of the management account. |
| <a name="output_organization"></a> [organization](#output\_organization) | The full aws\_organizations\_organization resource. Sensitive: it holds the name and email address of every account. |
| <a name="output_resource_policy_arn"></a> [resource\_policy\_arn](#output\_resource\_policy\_arn) | ARN of the organisation's resource policy, or null when there is none. |
| <a name="output_root_id"></a> [root\_id](#output\_root\_id) | Id of the organisation's root (r-...): the parent of the first level of organizational units and the widest target of a policy. Null with return\_organization\_only. |
| <a name="output_roots"></a> [roots](#output\_roots) | The organisation's roots: id, ARN, name and the state of each policy type. |
<!-- END_TF_DOCS -->
