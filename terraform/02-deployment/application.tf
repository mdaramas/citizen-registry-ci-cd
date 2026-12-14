resource "azurerm_network_interface" "app" {
  count               = local.app_count
  name                = format("%s-app-%02d-nic", var.prefix, count.index + 1)
  resource_group_name = azurerm_resource_group.runtime.name
  location            = local.location

  ip_configuration {
    name                          = "private"
    subnet_id                     = azurerm_subnet.app.id
    private_ip_address_allocation = "Static"
    private_ip_address            = cidrhost(local.app_cidr, 11 + count.index)
  }

  depends_on = [
    azurerm_subnet_network_security_group_association.app,
    azurerm_subnet_nat_gateway_association.app,
    azurerm_nat_gateway_public_ip_association.main
  ]
}

resource "azurerm_linux_virtual_machine" "app" {
  count                           = local.app_count
  name                            = format("%s-app-%02d", var.prefix, count.index + 1)
  resource_group_name             = azurerm_resource_group.runtime.name
  location                        = local.location
  size                            = var.app_vm_size
  admin_username                  = local.admin_user
  disable_password_authentication = true
  network_interface_ids           = [azurerm_network_interface.app[count.index].id]
  source_image_id                 = data.terraform_remote_state.preparation.outputs.app_image_id

  admin_ssh_key {
    username   = local.admin_user
    public_key = file(pathexpand(var.ssh_public_key_path))
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }

  custom_data = base64encode("#cloud-config\n${yamlencode({
    write_files = [
      {
        path        = "/etc/citizen/cloud.env"
        owner       = "root:root"
        permissions = "0600"
        content     = "DB_HOST=${azurerm_network_interface.db.private_ip_address}\nDB_USER=${local.db_user}\nDB_PASSWORD=${random_password.db.result}\nHOSTNAME=${format("%s-app-%02d", var.prefix, count.index + 1)}\n"
      },
      {
        path        = "/usr/local/sbin/citizen-app-init"
        owner       = "root:root"
        permissions = "0700"
        content     = file("${path.module}/templates/app-init.sh")
      }
    ]
    runcmd = [["/usr/local/sbin/citizen-app-init"]]
  })}")

  boot_diagnostics {}
  depends_on = [azurerm_linux_virtual_machine.db]
}

resource "azurerm_network_interface_backend_address_pool_association" "app" {
  count                   = local.app_count
  network_interface_id    = azurerm_network_interface.app[count.index].id
  ip_configuration_name   = "private"
  backend_address_pool_id = azurerm_lb_backend_address_pool.app.id
}

