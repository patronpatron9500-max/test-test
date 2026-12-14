# Creates the Azure resource group rg-tikner-test to hold all resources

resource "azurerm_resource_group" "this" {
  name     = var.resource_group
  location = var.location
}
