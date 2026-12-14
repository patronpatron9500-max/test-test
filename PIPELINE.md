# Deployment workflow — tiknertest-storage

`.github/workflows/tikner-deploy.yml` deploys the Terraform in `terraform/` to the **dev** environment from the `develop` branch. On a pull request it only runs the jobs that do not touch the cloud.

| Job | What it does | When |
| --- | --- | --- |
| `terraform_validate` | `fmt -check`, `init -backend=false`, `validate` | every run, pull requests included, automatic, at once |
| `terraform_plan_dev` | plans the changes; the plan is saved as a workflow artifact (`tfplan`, readable `tfplan.txt`) | on a push to `develop`, automatic, after `terraform_validate` |
| `terraform_apply_dev` | applies exactly the plan saved by `terraform_plan_dev` | on a push to `develop`, after a reviewer of the environment approves it, after `terraform_plan_dev` |
| `terraform_destroy_dev` | destroys everything the Terraform deployed | when the workflow is run by hand with `destroy`, after a reviewer of the environment approves it, at once |
| `terraform_plan_pull_request` | plans what merging the pull request would change, and says it in one comment on the pull request (destroyed resources first), updated at each push; it takes no state lock | on a pull request from this repository (never a fork's) |

## Environment to create

Settings → Environments → **New environment** `dev`, with **Required reviewers**: they approve every apply and destroy. Without reviewers, GitHub runs those jobs at once.

## Repository variables to create

Settings → Secrets and variables → Actions → **Variables** (not secrets: none of them is one, the workflow authenticates with short-lived GitHub OIDC tokens).

| Variable | Value |
| --- | --- |
| `ARM_CLIENT_ID` | Client id of the Entra ID application (or managed identity) trusting this repository's OIDC tokens |
| `ARM_TENANT_ID` | Entra ID tenant id |
| `ARM_SUBSCRIPTION_ID` | Subscription to deploy to |
| `TF_STATE_RESOURCE_GROUP` | Resource group of the storage account holding the Terraform state |
| `TF_STATE_STORAGE_ACCOUNT` | Storage account holding the Terraform state (the application needs Storage Blob Data Contributor on it) |
| `TF_STATE_CONTAINER` | Blob container of the Terraform state |
| `ARM_PLAN_CLIENT_ID` (optional) | A read-only identity for the pull requests' plan (reading the resources and the state), used instead of `ARM_CLIENT_ID`: a pull request then cannot change anything |

## Cloud side prerequisite

The cloud must trust GitHub's OIDC issuer `https://token.actions.githubusercontent.com` for this repository, with these subjects:
- `repo:<owner>/<repository>:ref:refs/heads/develop` for the plan (and the other jobs using the cloud),
- `repo:<owner>/<repository>:environment:dev` for the jobs that wait for its reviewers (apply, destroy).
- `repo:<owner>/<repository>:pull_request` for the pull requests' plan (on the read-only identity when you created one).

On azurerm: a federated credential on the application, one per subject.
