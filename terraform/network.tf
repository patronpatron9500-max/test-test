# Creates the virtual network and subnets required for private storage access, including a dedicated subnet for the private endpoint

locals {
  network_vnet_name = "vnet-tiknertest-dev"
  subnet_name       = "snet-pe-tiknertest-dev"
}

resource "azurerm_virtual_network" "this" {
  name                = local.network_vnet_name
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
  address_space       = [var.address_space]

  tags = {
    environment = "dev"
    project     = "tiknertest-storage"
  }
}

resource "azurerm_subnet" "network_private_endpoint" {
  name                 = local.subnet_name
  resource_group_name  = azurerm_resource_group.this.name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = [var.private_endpoint_subnet_prefix]

  # Private endpoints do not support network policies (UDRs / NSGs applied
  # to private endpoints) unless explicitly opted in.  The default is
  # "Disabled", which is the correct value for a pure private-endpoint subnet.
  private_endpoint_network_policies = "Disabled"
}
