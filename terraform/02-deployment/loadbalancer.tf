resource "azurerm_public_ip" "lb" {
  name                = "${var.prefix}-lb-ip"
  resource_group_name = azurerm_resource_group.runtime.name
  location            = local.location
  allocation_method   = "Static"
  sku                 = "Standard"
}

resource "azurerm_lb" "public" {
  name                = "${var.prefix}-lb"
  resource_group_name = azurerm_resource_group.runtime.name
  location            = local.location
  sku                 = "Standard"

  frontend_ip_configuration {
    name                 = "public"
    public_ip_address_id = azurerm_public_ip.lb.id
  }
}

resource "azurerm_lb_backend_address_pool" "app" {
  name            = "spring-boot-pool"
  loadbalancer_id = azurerm_lb.public.id
}

resource "azurerm_lb_probe" "health" {
  name                = "spring-boot-health"
  loadbalancer_id     = azurerm_lb.public.id
  protocol            = "Http"
  port                = 8080
  request_path        = "/actuator/health"
  interval_in_seconds = 15
  number_of_probes    = 2
}

resource "azurerm_lb_rule" "http" {
  name                           = "HTTP-to-Spring-Boot"
  loadbalancer_id                = azurerm_lb.public.id
  protocol                       = "Tcp"
  frontend_port                  = 80
  backend_port                   = 8080
  frontend_ip_configuration_name = "public"
  backend_address_pool_ids       = [azurerm_lb_backend_address_pool.app.id]
  probe_id                       = azurerm_lb_probe.health.id
  disable_outbound_snat          = true
  load_distribution              = "Default"
}

