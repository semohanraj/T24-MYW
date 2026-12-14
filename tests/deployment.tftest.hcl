mock_provider "azurerm" {}

variables {
  subscription_id      = "00000000-0000-0000-0000-000000000001"
  local_admin_password = "MockOnly-NotARealSecret!2026"
  domain_join_password = "MockOnly-NotADomainSecret!2026"
}

override_data {
  target = data.azurerm_virtual_network.existing
  values = {
    location = "malaysiawest"
  }
}

override_data {
  target = data.azurerm_subnet.existing
  values = {
    id = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-stsvm-nonprod-apmw-001/providers/Microsoft.Network/virtualNetworks/vnet-stsvm-nonprod-apmw-001/subnets/snet-stsvms"
  }
}

run "deployment_contract" {
  command = plan

  assert {
    condition = (
      toset(keys(azurerm_windows_virtual_machine.vm)) ==
      toset([for number in range(7, 17) : format("T24STSW22AZVM%02d", number)])
    )
    error_message = "The deployment must contain exactly VM07 through VM16."
  }

  assert {
    condition = alltrue([
      for name, vm in azurerm_windows_virtual_machine.vm :
      vm.computer_name == name &&
      vm.size == "Standard_D8as_v5" &&
      vm.zone == "1" &&
      vm.os_disk[0].storage_account_type == "StandardSSD_LRS" &&
      azurerm_network_interface.vm[name].ip_configuration[0].private_ip_address_allocation == "Dynamic" &&
      azurerm_network_interface.vm[name].ip_configuration[0].subnet_id == data.azurerm_subnet.existing.id &&
      azurerm_network_interface.vm[name].ip_configuration[0].public_ip_address_id == null
    ])
    error_message = "VMs must preserve their names, SKU, zone, and private-only networking in the existing subnet."
  }

  assert {
    condition = alltrue([
      for name, disk in azurerm_managed_disk.data :
      disk.disk_size_gb == 127 &&
      disk.storage_account_type == "StandardSSD_LRS" &&
      disk.zone == azurerm_windows_virtual_machine.vm[name].zone &&
      azurerm_virtual_machine_data_disk_attachment.data[name].lun == 0
    ])
    error_message = "Every VM must have one matching-zone 127 GiB Standard SSD data disk at LUN 0."
  }

  assert {
    condition = alltrue([
      for extension in azurerm_virtual_machine_extension.domain_join :
      extension.type == "JsonADDomainExtension" &&
      jsondecode(extension.settings).Name == "ewb.com" &&
      jsondecode(extension.settings).User == "cloudadmin@ewb.com" &&
      jsondecode(extension.settings).Restart == "true" &&
      jsondecode(extension.settings).Options == "3" &&
      jsondecode(extension.protected_settings).Password == var.domain_join_password
    ])
    error_message = "Every VM must use the requested domain/account and protected domain-join password."
  }
}

run "custom_names_and_domain" {
  command = plan

  variables {
    resource_group_name  = "rg-custom"
    virtual_network_name = "vnet-custom"
    subnet_name          = "snet-custom"
    image_name           = "custom-gen2-image"
    source_os_disk_id    = "/subscriptions/00000000-0000-0000-0000-000000000001/resourceGroups/rg-images/providers/Microsoft.Compute/disks/custom-source"
    vm_names             = ["CUSTOMVM01", "CUSTOMVM02"]
    local_admin_username = "customadmin"
    domain_name          = "ad.example.com"
    domain_join_username = "joiner@ad.example.com"
  }

  assert {
    condition = (
      toset(keys(azurerm_windows_virtual_machine.vm)) == toset(["CUSTOMVM01", "CUSTOMVM02"]) &&
      data.azurerm_resource_group.existing.name == var.resource_group_name &&
      data.azurerm_virtual_network.existing.name == var.virtual_network_name &&
      data.azurerm_subnet.existing.name == var.subnet_name &&
      azurerm_image.template.name == var.image_name &&
      azurerm_image.template.os_disk[0].managed_disk_id == var.source_os_disk_id
    )
    error_message = "Resource names and the source disk must respect input overrides."
  }

  assert {
    condition = alltrue([
      for name, vm in azurerm_windows_virtual_machine.vm :
      vm.computer_name == name &&
      vm.resource_group_name == var.resource_group_name &&
      vm.admin_username == var.local_admin_username &&
      azurerm_network_interface.vm[name].name == "${name}-nic" &&
      azurerm_managed_disk.data[name].name == "${name}-datadisk-01" &&
      jsondecode(azurerm_virtual_machine_extension.domain_join[name].settings).Name == var.domain_name &&
      jsondecode(azurerm_virtual_machine_extension.domain_join[name].settings).User == var.domain_join_username
    ])
    error_message = "VM names, related resources, administrator, and domain join must respect input overrides."
  }
}
