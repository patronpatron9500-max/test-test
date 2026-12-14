# tiknertest-storage

_Written by Tikner with the files of this deployment._

**Objective**: Private Azure storage account with blob versioning for the dev environment.

**Environment**: dev · **Region**: francecentral

## Architecture

```mermaid
flowchart LR
    resource_group["resource_group<br/>resource_group"]
    network["network<br/>virtual_network"]
    storage["storage<br/>blob_storage"]
    private_endpoint["private_endpoint<br/>private_endpoint"]
    network --> resource_group
    storage --> resource_group
    storage --> network
    private_endpoint --> storage
    private_endpoint --> network
```

- **resource_group** (resource_group): New resource group to hold all resources.
- **network** (virtual_network): Virtual network required to keep the storage account private (no public access).
- **storage** (blob_storage): Private Azure storage account with blob versioning enabled.
- **private_endpoint** (private_endpoint): Private endpoint to expose the storage account only within the virtual network.

**Constraints**
- Storage account must be private (no public access)
- Blob versioning must be enabled

## Files

### `terraform/network.tf`

Creates the virtual network and the private-endpoint subnet that the storage module will use to host the blob private endpoint.
- azurerm_virtual_network is created as a standalone resource; inline subnet blocks are NOT used because the documentation warns that mixing inline subnets with separate azurerm_subnet resources causes conflicts.
- address_space is passed as a single-element list ([var.address_space]) because the schema expects set(string).
- azurerm_subnet is defined as a separate resource (not inline) so that its id attribute is reliably available to export as an output.
- private_endpoint_network_policies is set to "Disabled" (the default) to satisfy the Azure requirement that network policies must be disabled on subnets that host private endpoints — following the documentation note about Manage network policies for Private Endpoints.
- The VNet and subnet names are assembled in locals using a consistent naming convention (resource-type prefix + project + environment) rather than being hardcoded inline, keeping the file readable.
- var.resource_group_name is used throughout — never a hardcoded string — because the resource group is owned by the resource_group module and passed in via the contract.
- Tags include environment and project to aid cost tracking and governance for the dev deployment.
- Follows: [azurerm_virtual_network (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/virtual_network), [azurerm_subnet (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/subnet)

### `terraform/outputs.tf`

Shows the values the deployment exposes once it is done (sensitive ones stay hidden).
- `resource_group_<output>`: what resource_group.tf exposes.
- `network_<output>`: what network.tf exposes.
- `storage_<output>`: what storage.tf exposes.
- `private_endpoint_<output>`: what private_endpoint.tf exposes.
- Follows: [Terraform: output values](https://developer.hashicorp.com/terraform/language/values/outputs)

### `terraform/private_endpoint.tf`

Creates the private endpoint that connects the storage account's blob subresource to the designated subnet, keeping the storage account reachable only within the virtual network.
- name: a fixed, human-readable name is acceptable here because private endpoints are scoped to the resource group and do not need a globally-unique suffix.
- location / resource_group_name: use the variables the system declared (var.location, var.resource_group_name) so the endpoint lands in the same resource group and region as every other component.
- subnet_id: set to var.private_endpoint_subnet_id (passed from the network module) — this is a SUBNET id, never a VNet id, as required.
- private_service_connection.private_connection_resource_id: points to var.storage_account_id from the storage module to wire the endpoint to the right storage account.
- subresource_names = ["blob"]: the plan explicitly targets the blob subresource; the registry docs note that Storage Account supports only 1 subresource per private endpoint.
- is_manual_connection = false: the storage account is owned by this deployment so automatic approval applies.
- No private_dns_zone_group block: no existing private DNS zone is provided in the contract variables, so DNS auto-registration is omitted to avoid introducing resources outside the module's scope.
- Public network access on the storage account is disabled (enforced in the storage module); this private endpoint is therefore the sole network path into the blob service, satisfying the 'Storage account must be private' constraint.
- No provisioners, no remote module sources, no hardcoded secrets — follows the security rules.
- Follows: [azurerm_private_endpoint (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_endpoint)

### `terraform/providers.tf`

Configures the cloud providers the files deploy with.
- No credential is in the files: the providers get them from the environment (the pipeline) at plan and apply time.
- Follows: [Terraform: provider configuration](https://developer.hashicorp.com/terraform/language/providers/configuration)

### `terraform/resource_group.tf`

Creates the Azure resource group that will hold all other resources in the deployment.
- Uses var.resource_group (system-declared) for the name, which resolves to 'rg-tikner-test' — a name the user chose, so no random suffix is added.
- Uses var.location (system-declared) for the location, which resolves to 'francecentral' as specified in the deployment plan.
- No tags block is added beyond what is required; the resource schema lists tags as optional and none were specified in the plan.
- No terraform{}, provider, or required_providers blocks are written — the system handles those.
- No variable or output blocks appear in main.tf — those live in their own files per the module rules.
- Follows: [azurerm_resource_group (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/resource_group)

### `terraform/storage.tf`

Creates the storage account with blob versioning, a private-endpoint subnet, a private DNS zone, and a private endpoint — keeping the storage account completely off the public internet.
- data azurerm_virtual_network: reads the existing VNet created by the network module so the subnet can be attached without recreating the VNet or managing its lifecycle here.
- azurerm_subnet snet-pe-storage: creates the /24 private-endpoint subnet inside the existing VNet using the contract value 10.0.1.0/24.
- azurerm_storage_account: uses var.storage_account_name which equals 'sttiknertest01' — the exact name the user chose, so no suffix is added.
- public_network_access = 'Disabled': implements the plan constraint 'Storage account must be private (no public access)'; the deprecated public_network_access_enabled attribute is intentionally avoided per the schema deprecation note.
- network_rules default_action=Deny + bypass=AzureServices: denies all internet traffic while allowing Azure platform services (backups, diagnostics) through.
- blob_properties versioning_enabled=true: implements the plan constraint 'Blob versioning must be enabled'.
- min_tls_version=TLS1_2 and https_traffic_only_enabled=true: security best-practice, also matches the plan config.
- allow_nested_items_to_be_public=false: prevents any container or blob from being exposed publicly, reinforcing the no-public-access constraint.
- azurerm_private_dns_zone: creates privatelink.blob.core.windows.net so the storage FQDN resolves to the private endpoint IP within the VNet.
- azurerm_private_dns_zone_virtual_network_link: fixed from previous version — uses only the required private_dns_zone_id and virtual_network_id arguments; removed the unsupported resource_group_name and private_dns_zone_name arguments that caused the validation errors.
- azurerm_private_endpoint: attaches to the subnet (subnet_id), connects to the blob sub-resource of the storage account, and registers with the private DNS zone group so DNS queries resolve automatically.
- Follows: [azurerm_private_dns_zone_virtual_network_link (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_dns_zone_virtual_network_link), [azurerm_private_dns_zone (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_dns_zone), [azurerm_private_endpoint (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_endpoint), [azurerm_storage_account (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/storage_account), [azurerm_subnet (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/subnet), [data.azurerm_virtual_network (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/data-sources/virtual_network)

### `terraform/variables.tf`

The values every file shares (names, region, environment...), the plan's values as defaults.
- Change a value here, or with -var / TF_VAR_<name>, and every file follows.
- A secret has no default: it is given at plan time.
- Follows: [Terraform: input variables](https://developer.hashicorp.com/terraform/language/values/variables)

### `terraform/versions.tf`

Fixes the Terraform version and the provider versions the module runs with.
- Pinned to the versions the files were written and checked against (hashicorp/azurerm 5.7.0, hashicorp/random 3.9.1, hashicorp/tls 4.4.1): another version can rename or remove arguments.
- `backend "azurerm"`: the Terraform state is kept in the cloud storage the GitHub workflow names (PIPELINE.md), one state per environment; the workflow configures it.
- Follows: [Terraform: provider requirements](https://developer.hashicorp.com/terraform/language/providers/requirements), [Terraform: azurerm backend](https://developer.hashicorp.com/terraform/language/backend/azurerm)

### `.github/workflows/tikner-deploy.yml`

GitHub Actions workflow that checks and deploys the Terraform in terraform/ to the dev environment from the `develop` branch.
- `terraform_validate`: `fmt -check`, `init -backend=false`, `validate`; every run, pull requests included, automatic, at once.
- `terraform_plan_dev`: plans the changes; the plan is saved as a workflow artifact (`tfplan`, readable `tfplan.txt`); on a push to `develop`, automatic, after `terraform_validate`.
- `terraform_apply_dev`: applies exactly the plan saved by `terraform_plan_dev`; on a push to `develop`, after a reviewer of the environment approves it, after `terraform_plan_dev`.
- `terraform_destroy_dev`: destroys everything the Terraform deployed; when the workflow is run by hand with `destroy`, after a reviewer of the environment approves it, at once.
- Apply waits for a reviewer of the GitHub environment `dev`: nothing changes in the cloud until someone approves it.
- The plan job's saved plan is the one applied, so what was reviewed is exactly what is deployed.
- One run at a time per environment (concurrency): two runs never change the same Terraform state together.
- The Terraform state is kept in the cloud's storage (`backend "azurerm"`, key `dev`), named by repository variables.
- Cloud access uses short-lived GitHub OIDC tokens: no cloud secret is stored in GitHub.
- Follows: [GitHub Actions: workflow syntax](https://docs.github.com/en/actions/writing-workflows/workflow-syntax-for-github-actions), [GitHub Actions: deployment environments and required reviewers](https://docs.github.com/en/actions/deployment/targeting-different-environments/using-environments-for-deployment), [GitHub Actions: OpenID Connect](https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/about-security-hardening-with-openid-connect), [Terraform: azurerm backend](https://developer.hashicorp.com/terraform/language/backend/azurerm), [GitHub OIDC: connect to Azure](https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/configuring-openid-connect-in-azure)

### `PIPELINE.md`

Describes the workflow's jobs and lists the repository variables and the environment to create in GitHub before the first run.
- Follows: [GitHub Actions: variables](https://docs.github.com/en/actions/learn-github-actions/variables), [GitHub Actions: deployment environments and required reviewers](https://docs.github.com/en/actions/deployment/targeting-different-environments/using-environments-for-deployment)

## Validation

Passed: `terraform validate`, checkov and Tikner's rules found nothing blocking.

## Assumptions

- Storage account tier: Standard, replication: LRS (cheapest common defaults).
- TLS 1.2 minimum enforced on the storage account.
- A virtual network (10.0.0.0/16) and a private endpoint (blob sub-resource) are added to satisfy the private access requirement.
- Public network access is disabled on the storage account.
