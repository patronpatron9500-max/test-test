output "resource_group_resource_group_name" {
  value = azurerm_resource_group.this.name
}

output "network_private_endpoint_subnet_id" {
  value = azurerm_subnet.network_private_endpoint.id
}

output "storage_storage_account_id" {
  value = azurerm_storage_account.this.id
}

output "private_endpoint_private_endpoint_id" {
  value = azurerm_private_endpoint.this.id
}

output "private_endpoint_private_endpoint_ip_address" {
  value = azurerm_private_endpoint.this.private_service_connection[0].private_ip_address
}
