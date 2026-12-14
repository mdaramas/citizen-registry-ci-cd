resource "azurerm_virtual_network" "main" {
  name                = "${var.prefix}-vnet"
  resource_group_name = azurerm_resource_group.runtime.name
  location            = local.location
  address_space       = ["10.10.0.0/16"]
}

resource "azurerm_subnet" "app" {
  name                 = "application"
  resource_group_name  = azurerm_resource_group.runtime.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [local.app_cidr]
  default_outbound_access_enabled = false
}

resource "azurerm_subnet" "db" {
  name                 = "database"
  resource_group_name  = azurerm_resource_group.runtime.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = [local.db_cidr]
  default_outbound_access_enabled = false
}

# Ρητή εξερχόμενη πρόσβαση για Azure VM Agent και ενημερώσεις.
# Δεν δίνει δημόσια IP στα VM και δεν επιτρέπει inbound συνδέσεις.
resource "azurerm_public_ip" "nat" {
  name                = "${var.prefix}-nat-ip"
  resource_group_name = azurerm_resource_group.runtime.name
  location            = local.location
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_nat_gateway" "main" {
  name                = "${var.prefix}-nat"
  resource_group_name = azurerm_resource_group.runtime.name
  location            = local.location
  sku_name            = "Standard"
}

resource "azurerm_nat_gateway_public_ip_association" "main" {
  nat_gateway_id       = azurerm_nat_gateway.main.id
  public_ip_address_id = azurerm_public_ip.nat.id
}

resource "azurerm_subnet_nat_gateway_association" "app" {
  subnet_id      = azurerm_subnet.app.id
  nat_gateway_id = azurerm_nat_gateway.main.id
}

resource "azurerm_subnet_nat_gateway_association" "db" {
  subnet_id      = azurerm_subnet.db.id
  nat_gateway_id = azurerm_nat_gateway.main.id
}

