# Creates a private endpoint for the storage account blob subresource so it is reachable only within the virtual network

locals {
  pe_name  = "pe-sttiknertest01-blob"
  psc_name = "psc-sttiknertest01-blob"
}

resource "azurerm_private_endpoint" "this" {
  name                = local.pe_name
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
  subnet_id           = azurerm_subnet.network_private_endpoint.id

  private_service_connection {
    name                           = local.psc_name
    private_connection_resource_id = azurerm_storage_account.this.id
    subresource_names              = ["blob"]
    is_manual_connection           = false
  }
}
