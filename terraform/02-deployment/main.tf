data "terraform_remote_state" "preparation" {
  backend = "local"
  config = {
    path = "${path.module}/../01-preparation/terraform.tfstate"
  }
}

locals {
  location   = data.terraform_remote_state.preparation.outputs.location
  app_cidr   = "10.10.1.0/24"
  db_cidr    = "10.10.2.0/24"
  db_ip      = "10.10.2.10"
  app_count  = 3
  admin_user = "azureuser"
  db_user    = "citizen"
}

resource "azurerm_resource_group" "runtime" {
  name     = "${var.prefix}-runtime-rg"
  location = local.location
  tags     = { project = "l3689", phase = "deployment" }
}

resource "random_password" "db" {
  length  = 32
  special = false
}

