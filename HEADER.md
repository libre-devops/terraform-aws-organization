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
