resource "azurerm_network_interface" "db" {
  name                = "${var.prefix}-db-nic"
  resource_group_name = azurerm_resource_group.runtime.name
  location            = local.location

  ip_configuration {
    name                          = "private"
    subnet_id                     = azurerm_subnet.db.id
    private_ip_address_allocation = "Static"
    private_ip_address            = local.db_ip
  }
  depends_on = [
    azurerm_subnet_network_security_group_association.db,
    azurerm_subnet_nat_gateway_association.db,
    azurerm_nat_gateway_public_ip_association.main
  ]
}

resource "azurerm_linux_virtual_machine" "db" {
  name                            = "${var.prefix}-db-01"
  resource_group_name             = azurerm_resource_group.runtime.name
  location                        = local.location
  size                            = var.db_vm_size
  admin_username                  = local.admin_user
  disable_password_authentication = true
  network_interface_ids           = [azurerm_network_interface.db.id]
  source_image_id                 = data.terraform_remote_state.preparation.outputs.db_image_id

  admin_ssh_key {
    username   = local.admin_user
    public_key = file(pathexpand(var.ssh_public_key_path))
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }

  custom_data = base64encode("#cloud-config\n${yamlencode({
    write_files = [{
      path        = "/usr/local/sbin/citizen-db-init"
      owner       = "root:root"
      permissions = "0700"
      content = templatefile("${path.module}/templates/db-init.sh.tftpl", {
        db_ip       = local.db_ip
        app_cidr    = local.app_cidr
        db_password = random_password.db.result
      })
    }]
    runcmd = [["/usr/local/sbin/citizen-db-init"]]
  })}")

  boot_diagnostics {}
}

