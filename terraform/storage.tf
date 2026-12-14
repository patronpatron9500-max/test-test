# Creates the private Azure storage account with blob versioning enabled and no public network access

###############################################################################
# Data sources – read the VNet that the network module already created so we  #
# can attach a new private-endpoint subnet to it.                              #
###############################################################################
data "azurerm_virtual_network" "this" {
  name                = local.storage_vnet_name
  resource_group_name = azurerm_resource_group.this.name
}

###############################################################################
# Locals                                                                       #
###############################################################################
locals {
  # Conventional VNet name produced by the network module (same resource group,
  # same location, same project name used throughout the deployment plan).
  storage_vnet_name = "vnet-tiknertest"

  tags = {
    environment = "dev"
    project     = "tiknertest-storage"
  }
}

###############################################################################
# Subnet for the private endpoint                                              #
# (10.0.1.0/24 – from the contract's private_endpoint_subnet_prefix)          #
###############################################################################
resource "azurerm_subnet" "storage_private_endpoint" {
  name                 = "snet-pe-storage"
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = data.azurerm_virtual_network.this.name
  address_prefixes     = ["10.0.1.0/24"]
}

###############################################################################
# Storage account                                                              #
###############################################################################
resource "azurerm_storage_account" "this" {
  name                     = var.storage_account_name # sttiknertest01 – name the user chose
  resource_group_name      = azurerm_resource_group.this.name
  location                 = var.location
  account_tier             = var.account_tier
  account_replication_type = var.replication_type
  account_kind             = "StorageV2"

  # Security hardening
  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  allow_nested_items_to_be_public = false
  shared_access_key_enabled       = true

  # Disable ALL public network access – the account is reachable only via the
  # private endpoint created below (plan constraint: "no public access").
  public_network_access = "Disabled"

  # Network rules: deny everything from the public internet; AzureServices
  # bypass is kept for platform-level operations (backups, diagnostics).
  network_rules {
    default_action = "Deny"
    bypass         = ["AzureServices"]
  }

  # Blob versioning (plan constraint: "blob versioning must be enabled").
  blob_properties {
    versioning_enabled = true

    # Soft-delete safety nets for blobs and containers (7-day defaults).
    delete_retention_policy {
      days = 7
    }
    container_delete_retention_policy {
      days = 7
    }
  }

  tags = local.tags
}

###############################################################################
# Private DNS zone for blob storage                                            #
# Required so that names like sttiknertest01.blob.core.windows.net resolve to  #
# the private endpoint IP inside the VNet.                                     #
###############################################################################
resource "azurerm_private_dns_zone" "blob" {
  name                = "privatelink.blob.core.windows.net"
  resource_group_name = azurerm_resource_group.this.name

  tags = local.tags
}

# Link the private DNS zone to the virtual network so VMs / services inside it
# resolve the private IP automatically.
# The azurerm_private_dns_zone_virtual_network_link resource takes only
# private_dns_zone_id and virtual_network_id — no resource_group_name or
# private_dns_zone_name arguments (fixed from previous version).
resource "azurerm_private_dns_zone_virtual_network_link" "blob" {
  name                 = "link-blob-vnet"
  private_dns_zone_id  = azurerm_private_dns_zone.blob.id
  virtual_network_id   = data.azurerm_virtual_network.this.id
  registration_enabled = false

  tags = local.tags
}

###############################################################################
# Private endpoint                                                             #
# Exposes the blob sub-resource of the storage account inside the VNet only.  #
###############################################################################
resource "azurerm_private_endpoint" "blob" {
  name                = "pe-${var.storage_account_name}-blob"
  resource_group_name = azurerm_resource_group.this.name
  location            = var.location
  subnet_id           = azurerm_subnet.storage_private_endpoint.id

  private_service_connection {
    name                           = "psc-${var.storage_account_name}-blob"
    private_connection_resource_id = azurerm_storage_account.this.id
    subresource_names              = ["blob"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "dns-zone-group-blob"
    private_dns_zone_ids = [azurerm_private_dns_zone.blob.id]
  }

  tags = local.tags
}
