locals {
  roles        = toset(["app", "db"])
  gallery_name = replace(var.prefix, "-", "_")
  build_scripts = {
    app = templatefile("${path.module}/scripts/build-app-image.sh.tftpl", { git_ref = var.git_ref })
    db  = file("${path.module}/scripts/build-db-image.sh")
  }
  image_ids = {
    for role in local.roles : role => "${azurerm_shared_image.role[role].id}/versions/${var.image_version}"
  }
}

resource "azurerm_resource_group" "images" {
  name     = "${var.prefix}-images-rg"
  location = var.location
  tags     = { project = "l3689", phase = "preparation" }
}

resource "azurerm_shared_image_gallery" "images" {
  name                = local.gallery_name
  resource_group_name = azurerm_resource_group.images.name
  location            = azurerm_resource_group.images.location
}

resource "azurerm_shared_image" "role" {
  for_each            = local.roles
  name                = "citizen-${each.key}"
  gallery_name        = azurerm_shared_image_gallery.images.name
  resource_group_name = azurerm_resource_group.images.name
  location            = azurerm_resource_group.images.location
  os_type             = "Linux"
  hyper_v_generation  = "V2"

  identifier {
    publisher = "citizenregistry"
    offer     = "l3689"
    sku       = each.key
  }
}

resource "azurerm_user_assigned_identity" "builder" {
  name                = "${var.prefix}-builder"
  resource_group_name = azurerm_resource_group.images.name
  location            = azurerm_resource_group.images.location
}

# Ο ρόλος περιορίζεται στο αποκλειστικό resource group εικόνων.
resource "azurerm_role_assignment" "builder" {
  scope                            = azurerm_resource_group.images.id
  role_definition_name             = "Contributor"
  principal_id                     = azurerm_user_assigned_identity.builder.principal_id
  skip_service_principal_aad_check = true
}

resource "azapi_resource" "template" {
  for_each  = local.roles
  type      = "Microsoft.VirtualMachineImages/imageTemplates@2023-07-01"
  name      = "${var.prefix}-${each.key}-builder"
  parent_id = azurerm_resource_group.images.id
  location  = azurerm_resource_group.images.location

  identity {
    type         = "UserAssigned"
    identity_ids = [azurerm_user_assigned_identity.builder.id]
  }

  body = {
    properties = {
      buildTimeoutInMinutes = 90
      vmProfile = {
        vmSize       = var.builder_vm_size
        osDiskSizeGB = 40
      }
      source = {
        type      = "PlatformImage"
        publisher = "Canonical"
        offer     = "ubuntu-24_04-lts"
        sku       = "server"
        version   = "latest"
      }
      customize = [{
        type = "Shell"
        name = "Install-${each.key}"
        inline = [
          "set -e",
          "echo '${base64encode(local.build_scripts[each.key])}' | base64 -d > /tmp/citizen-image-build.sh",
          "sudo bash /tmp/citizen-image-build.sh",
          "rm -f /tmp/citizen-image-build.sh"
        ]
      }]
      distribute = [{
        type          = "SharedImage"
        galleryImageId = local.image_ids[each.key]
        runOutputName = "citizen-${each.key}"
        targetRegions = [{
          name               = var.location
          replicaCount       = 1
          storageAccountType = "Standard_LRS"
        }]
        artifactTags = { project = "l3689", role = each.key }
      }]
    }
  }

  depends_on = [azurerm_role_assignment.builder]
  timeouts {
    create = "30m"
    delete = "30m"
  }
}

# Η δημιουργία του image template δεν εκτελεί το build.
# Η Terraform apply εκκινεί και περιμένει πραγματική δημιουργία της έκδοσης.
resource "terraform_data" "build" {
  for_each = local.roles
  input = {
    template_id = azapi_resource.template[each.key].id
    image_id    = local.image_ids[each.key]
    rg          = azurerm_resource_group.images.name
    gallery     = azurerm_shared_image_gallery.images.name
    definition  = azurerm_shared_image.role[each.key].name
    version     = var.image_version
  }
  triggers_replace = [
    azapi_resource.template[each.key].id,
    var.image_version,
    sha256(local.build_scripts[each.key])
  ]

  provisioner "local-exec" {
    interpreter = ["bash", "-c"]
    command     = "bash \"${path.module}/scripts/run-image-build.sh\""
    environment = {
      TEMPLATE_ID = self.input.template_id
      IMAGE_ID    = self.input.image_id
      RG          = self.input.rg
      GALLERY     = self.input.gallery
      DEFINITION  = self.input.definition
      VERSION     = self.input.version
    }
  }

  # Τα image versions δημιουργούνται από AIB και όχι από azurerm.
  # Πρέπει να αφαιρεθούν πριν από τις image definitions.
  provisioner "local-exec" {
    when        = destroy
    interpreter = ["bash", "-c"]
    command     = "az sig image-version delete --resource-group \"$RG\" --gallery-name \"$GALLERY\" --gallery-image-definition \"$DEFINITION\" --gallery-image-version \"$VERSION\" --only-show-errors"
    environment = {
      RG         = self.input.rg
      GALLERY    = self.input.gallery
      DEFINITION = self.input.definition
      VERSION    = self.input.version
    }
  }
}

