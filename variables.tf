variable "subscription_id" {
  description = "Target Azure subscription containing the existing resource group and network."
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$", var.subscription_id))
    error_message = "subscription_id must be an Azure subscription UUID."
  }
}

variable "location" {
  description = "Azure region for the image, VMs, network interfaces, and disks; must match the existing VNet."
  type        = string
  default     = "malaysiawest"
  nullable    = false
}

variable "resource_group_name" {
  description = "Existing resource group containing the network and receiving the new VM resources."
  type        = string
  default     = "rg-stsvm-nonprod-apmw-001"
  nullable    = false
}

variable "virtual_network_name" {
  description = "Existing virtual network name."
  type        = string
  default     = "vnet-stsvm-nonprod-apmw-001"
  nullable    = false
}

variable "subnet_name" {
  description = "Existing subnet to receive the VM network interfaces."
  type        = string
  default     = "snet-stsvms"
  nullable    = false
}

variable "source_os_disk_id" {
  description = "Resource ID of the existing Sysprep-generalized Windows Gen2 OS disk."
  type        = string
  default     = "/subscriptions/b081fef1-9c44-4c73-961f-39d021466093/resourceGroups/rg-stsvm-nonprod-apse-001/providers/Microsoft.Compute/disks/STS_OS_Template"
  nullable    = false
}

variable "image_name" {
  description = "Name of the reusable managed image created from the source OS disk."
  type        = string
  default     = "STS_OS_Template-gen2-image"
  nullable    = false
}

variable "vm_names" {
  description = "VM and Windows computer names; related NIC and disk names are derived from these."
  type        = set(string)
  default = [
    "T24STSW22AZVM07",
    "T24STSW22AZVM08",
    "T24STSW22AZVM09",
    "T24STSW22AZVM10",
    "T24STSW22AZVM11",
    "T24STSW22AZVM12",
    "T24STSW22AZVM13",
    "T24STSW22AZVM14",
    "T24STSW22AZVM15",
    "T24STSW22AZVM16",
  ]
  nullable = false
}

variable "local_admin_username" {
  description = "Local administrator username provisioned on each Windows VM."
  type        = string
  default     = "localadmin"
  nullable    = false
}

variable "domain_name" {
  description = "Active Directory DNS domain to join."
  type        = string
  default     = "ewb.com"
  nullable    = false
}

variable "domain_join_username" {
  description = "Domain-qualified account permitted to join the VMs to Active Directory."
  type        = string
  default     = "cloudadmin@ewb.com"
  nullable    = false
}

variable "local_admin_password" {
  description = "Local administrator password. Supply securely at deployment; do not commit."
  type        = string
  sensitive   = true
  nullable    = false

  validation {
    condition = (
      length(var.local_admin_password) >= 12 &&
      length(var.local_admin_password) <= 123 &&
      length(regexall("[a-z]", var.local_admin_password)) > 0 &&
      length(regexall("[A-Z]", var.local_admin_password)) > 0 &&
      length(regexall("[0-9]", var.local_admin_password)) > 0 &&
      length(regexall("[^a-zA-Z0-9]", var.local_admin_password)) > 0
    )
    error_message = "Use 12-123 characters including uppercase, lowercase, a number, and a special character."
  }
}

variable "domain_join_password" {
  description = "Password for the domain-join account, which must have permission to join all requested computers."
  type        = string
  sensitive   = true
  nullable    = false

  validation {
    condition     = length(var.domain_join_password) > 0
    error_message = "domain_join_password must not be empty."
  }
}
