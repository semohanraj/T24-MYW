# STS Windows VMs

Creates ten Windows Gen2 VMs, `T24STSW22AZVM07` through
`T24STSW22AZVM16`, in Malaysia West, availability zone 1.

- SKU: `Standard_D8as_v5` (80 vCPUs total).
- Existing resource group: `rg-stsvm-nonprod-apmw-001`.
- Existing VNet: `vnet-stsvm-nonprod-apmw-001`.
- Existing subnet: `snet-stsvms` (`172.16.133.192/26`).
- Dynamic private IPs only; no public IP, NSG, DNS, or subnet changes.
- OS disk: Standard SSD LRS, with size inherited from the source image.
- One new 127 GiB Standard SSD LRS data disk per VM at LUN 0, zone 1.
  Disks are attached only, not initialized or formatted.
- Local administrator: `localadmin`.
- AD join: `ewb.com`, using `cloudadmin@ewb.com`, with no explicit OU.
  The domain's default computer-account placement applies. Joining reboots VMs.

The resource group, VNet, and subnet are read-only Terraform data sources.
No import is necessary. The source disk is referenced only; Terraform does not
manage, generalize, or delete it.

## Image prerequisite

The supplied `STS_OS_Template` resource is a managed disk, not a VM image.
Based on the confirmed Sysprep-generalized Windows Gen2 source, Terraform
creates `STS_OS_Template-gen2-image` in the target resource group, then creates
the ten VMs from it. The source disk is in resource group
`rg-stsvm-nonprod-apse-001` in subscription
`b081fef1-9c44-4c73-961f-39d021466093`; its confirmed location is Malaysia West
despite the resource group's name.

The source must actually have completed Sysprep generalization and shutdown.
Setting `os_state = "Generalized"` does not perform Sysprep. The image must
support Azure VM provisioning and have a working Azure Windows VM Agent.
Do not use a specialized or still-domain-joined source disk.

## Prerequisites

- Terraform >= 1.7 and Azure CLI authentication (`az login`), or another
  supported AzureRM authentication method.
- Set the target subscription ID before planning. The authenticated identity
  needs read access to the existing network and source disk and permission
  to create images, NICs, VMs, disks, and extensions in the target group.
- Confirm `Standard_D8as_v5` capacity in Malaysia West zone 1 and enough
  regional and Dasv5-family vCPU quota for 80 additional vCPUs.
- At least ten currently unused subnet addresses.
- Existing VNet DNS, routing, and security rules must allow AD DNS resolution,
  domain-controller communication, and Azure VM Agent/extension traffic.
  This configuration does not modify those settings.
- The domain-join account must have permission to create or reuse all ten
  computer accounts. The default domain machine-account quota may already
  be partly consumed; delegate join permissions as needed.
- Any required Azure Policy tags, licensing changes, or image-specific
  Marketplace purchase-plan requirements must be resolved before deployment;
  none were requested in this configuration.

## Validate and deploy

Deployment-specific names, the source disk ID, location, local administrator
username, and domain settings are declared in [variables.tf](./variables.tf).
Defaults preserve the deployment described above. Override them in your local
`terraform.tfvars` without changing `main.tf`; see
[terraform.tfvars.example](./terraform.tfvars.example). `domain_join_username`
is a domain-qualified account (for example, a UPN); update it along with
`domain_name` when targeting another domain.

Run from this directory in PowerShell:

```powershell
az login
Copy-Item .\terraform.tfvars.example .\terraform.tfvars
# Edit terraform.tfvars and replace the subscription ID placeholder.
terraform init
terraform fmt -check
terraform validate
terraform test
terraform plan
# Review the plan before approving deployment.
terraform apply
terraform output virtual_machines
```

Terraform prompts for `local_admin_password` and `domain_join_password`.
Enter them interactively, or supply them through a secure automation secret
store as `TF_VAR_local_admin_password` and `TF_VAR_domain_join_password`.
Use separate credentials; never put passwords in committed files or CLI
arguments. Rotate any credentials previously disclosed in chat.

Sensitive variables hide values in normal CLI output, but passwords are still
stored in Terraform state. Restrict access to local state and backups. For
shared/production workflows, configure an access-controlled encrypted remote
backend before deployment; no backend was assumed or provisioned here.
Saved plan files also require protection.

The configuration creates 51 resources: one reusable image and ten each of
NICs, VMs, data disks, disk attachments, and domain-join extensions. The ten
OS disks are also created by Azure as part of the VM resources.
`terraform test` uses a mock provider and does not access or modify Azure.

After deployment, verify all ten extensions show success and confirm domain
membership and private connectivity inside Windows. Local validation does
not verify Azure capacity, source-image bootability, or actual domain joining.
`terraform destroy` removes the newly managed resources, including VM OS and
data disks; it leaves the existing network, resource group, and source disk
alone. Deleting Azure VMs does not remove their AD computer accounts.

## References

- [AzureRM provider](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)
- [Managed image resource](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/image)
- [Windows VM resource](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/windows_virtual_machine)
- [VM extension resource](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/virtual_machine_extension)
- [Microsoft domain-join extension example](https://learn.microsoft.com/en-us/entra/identity/domain-services/join-windows-vm-template)
