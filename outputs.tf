output "virtual_machines" {
  description = "VM resource IDs and assigned private IP addresses, keyed by VM name."
  value = {
    for name in var.vm_names : name => {
      id                 = azurerm_windows_virtual_machine.vm[name].id
      private_ip_address = azurerm_network_interface.vm[name].private_ip_address
    }
  }

  depends_on = [azurerm_virtual_machine_extension.domain_join]
}
