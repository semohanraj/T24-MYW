data "azurerm_resource_group" "existing" {
  name = var.resource_group_name
}

data "azurerm_virtual_network" "existing" {
  name                = var.virtual_network_name
  resource_group_name = data.azurerm_resource_group.existing.name
}

data "azurerm_subnet" "existing" {
  name                 = var.subnet_name
  virtual_network_name = data.azurerm_virtual_network.existing.name
  resource_group_name  = data.azurerm_resource_group.existing.name
}

resource "azurerm_image" "template" {
  name                = var.image_name
  location            = var.location
  resource_group_name = data.azurerm_resource_group.existing.name
  hyper_v_generation  = "V2"

  os_disk {
    os_type         = "Windows"
    os_state        = "Generalized"
    managed_disk_id = var.source_os_disk_id
    storage_type    = "StandardSSD_LRS"
  }
}

resource "azurerm_network_interface" "vm" {
  for_each = var.vm_names

  name                = "${each.key}-nic"
  location            = var.location
  resource_group_name = data.azurerm_resource_group.existing.name

  ip_configuration {
    name                          = "primary"
    primary                       = true
    subnet_id                     = data.azurerm_subnet.existing.id
    private_ip_address_allocation = "Dynamic"
  }

  lifecycle {
    precondition {
      condition     = lower(replace(data.azurerm_virtual_network.existing.location, " ", "")) == lower(replace(var.location, " ", ""))
      error_message = "The existing VNet must be in the configured location to attach these VM network interfaces."
    }
  }
}

resource "azurerm_windows_virtual_machine" "vm" {
  for_each = var.vm_names

  name                  = each.key
  computer_name         = each.key
  location              = var.location
  resource_group_name   = data.azurerm_resource_group.existing.name
  size                  = "Standard_D8as_v5"
  zone                  = "1"
  admin_username        = var.local_admin_username
  admin_password        = var.local_admin_password
  source_image_id       = azurerm_image.template.id
  network_interface_ids = [azurerm_network_interface.vm[each.key].id]
  provision_vm_agent    = true

  os_disk {
    name                 = "${each.key}-osdisk"
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }
}

resource "azurerm_managed_disk" "data" {
  for_each = var.vm_names

  name                 = "${each.key}-datadisk-01"
  location             = var.location
  resource_group_name  = data.azurerm_resource_group.existing.name
  storage_account_type = "StandardSSD_LRS"
  create_option        = "Empty"
  disk_size_gb         = 127
  zone                 = "1"
}

resource "azurerm_virtual_machine_data_disk_attachment" "data" {
  for_each = var.vm_names

  managed_disk_id    = azurerm_managed_disk.data[each.key].id
  virtual_machine_id = azurerm_windows_virtual_machine.vm[each.key].id
  lun                = 0
  caching            = "None"
}

resource "azurerm_virtual_machine_extension" "domain_join" {
  for_each = var.vm_names

  name                       = "domain-join"
  virtual_machine_id         = azurerm_windows_virtual_machine.vm[each.key].id
  publisher                  = "Microsoft.Compute"
  type                       = "JsonADDomainExtension"
  type_handler_version       = "1.3"
  auto_upgrade_minor_version = true

  settings = jsonencode({
    Name    = var.domain_name
    User    = var.domain_join_username
    Restart = "true"
    # NETSETUP_JOIN_DOMAIN (1) | NETSETUP_ACCT_CREATE (2).
    Options = "3"
  })

  protected_settings = jsonencode({
    Password = var.domain_join_password
  })

  depends_on = [azurerm_virtual_machine_data_disk_attachment.data]
}
