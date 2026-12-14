output "resource_group" {
  value = azurerm_resource_group.runtime.name
}

output "public_ip" {
  value = azurerm_public_ip.lb.ip_address
}

output "api_url" {
  value = "http://${azurerm_public_ip.lb.ip_address}/api/citizens"
}

output "health_url" {
  value = "http://${azurerm_public_ip.lb.ip_address}/actuator/health"
}

output "application_private_ips" {
  value = azurerm_network_interface.app[*].private_ip_address
}

output "database_private_ip" {
  value = azurerm_network_interface.db.private_ip_address
}

