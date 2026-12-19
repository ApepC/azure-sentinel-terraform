# ── Module: Linux Virtual Machine ───────────────────────────
# Ubuntu 22.04 LTS, Trusted Launch, SSH-key sign-in, Azure Monitor Agent,
# system-assigned identity, no public IP, auto-shutdown

# ── Network Interface ────────────────────────────────────────
resource "azurerm_network_interface" "main" {
  name                = "nic-vm-${var.prefix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags

  ip_configuration {
    name                          = "ipconfig1"
    subnet_id                     = var.subnet_id
    private_ip_address_allocation = "Dynamic"
    # No public IP — access via Bastion only
  }
}

# ── Linux Virtual Machine ────────────────────────────────────
resource "azurerm_linux_virtual_machine" "main" {
  name                = "vm-${var.prefix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  size                = var.vm_size
  admin_username      = var.admin_username
  tags                = var.tags

  # SSH keys only: password sign-in is turned off.
  disable_password_authentication = true

  admin_ssh_key {
    username   = var.admin_username
    public_key = var.admin_ssh_public_key
  }

  network_interface_ids = [azurerm_network_interface.main.id]

  # System-assigned managed identity — grants a principal_id for
  # downstream role assignments (e.g. Key Vault Secrets User).
  identity {
    type = "SystemAssigned"
  }

  os_disk {
    name                 = "osdisk-vm-${var.prefix}"
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
    disk_size_gb         = 64
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts-gen2"
    version   = "latest"
  }

  # Trusted Launch — Secure Boot + vTPM
  secure_boot_enabled = true
  vtpm_enabled        = true

  boot_diagnostics {
    # Empty block = use managed storage account
  }

  patch_mode         = "AutomaticByPlatform"
  provision_vm_agent = true
}

# ── Linux Patch Extension (required by patch_mode = AutomaticByPlatform) ──
resource "azurerm_virtual_machine_extension" "patch" {
  name                       = "LinuxPatchExtension"
  virtual_machine_id         = azurerm_linux_virtual_machine.main.id
  publisher                  = "Microsoft.CPlat.Core"
  type                       = "LinuxPatchExtension"
  type_handler_version       = "1.0"
  auto_upgrade_minor_version = true

  settings = jsonencode({
    patchMode = "AutomaticByPlatform"
  })
}

# ── Azure Monitor Agent → Log Analytics ─────────────────────
# Replaces the Log Analytics (OMS) agent, which Microsoft retired in August 2024.
# The agent signs in with the VM's managed identity, so no workspace key is needed.
resource "azurerm_virtual_machine_extension" "ama" {
  name                       = "AzureMonitorLinuxAgent"
  virtual_machine_id         = azurerm_linux_virtual_machine.main.id
  publisher                  = "Microsoft.Azure.Monitor"
  type                       = "AzureMonitorLinuxAgent"
  type_handler_version       = "1.0"
  auto_upgrade_minor_version = true
  automatic_upgrade_enabled  = true
}

# What the agent collects and where it sends it
resource "azurerm_monitor_data_collection_rule" "vm" {
  name                = "dcr-vm-${var.prefix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  kind                = "Linux"
  tags                = var.tags

  destinations {
    log_analytics {
      name                  = "logAnalytics"
      workspace_resource_id = var.log_analytics_workspace_id
    }
  }

  data_flow {
    streams      = ["Microsoft-Syslog", "Microsoft-Perf"]
    destinations = ["logAnalytics"]
  }

  data_sources {
    syslog {
      name           = "syslog"
      streams        = ["Microsoft-Syslog"]
      facility_names = ["auth", "authpriv", "daemon", "kern", "syslog"]
      log_levels     = ["Warning", "Error", "Critical", "Alert", "Emergency"]
    }

    performance_counter {
      name                          = "perf"
      streams                       = ["Microsoft-Perf"]
      sampling_frequency_in_seconds = 60
      counter_specifiers = [
        "Processor(*)\\% Processor Time",
        "Memory(*)\\% Used Memory",
        "Logical Disk(*)\\% Used Space",
      ]
    }
  }
}

resource "azurerm_monitor_data_collection_rule_association" "vm" {
  name                    = "dcra-vm-${var.prefix}"
  target_resource_id      = azurerm_linux_virtual_machine.main.id
  data_collection_rule_id = azurerm_monitor_data_collection_rule.vm.id
}

# ── Auto-shutdown (cost control) ─────────────────────────────
resource "azurerm_dev_test_global_vm_shutdown_schedule" "main" {
  virtual_machine_id = azurerm_linux_virtual_machine.main.id
  location           = var.location
  enabled            = true

  daily_recurrence_time = "2300"
  timezone              = "UTC"

  notification_settings {
    enabled = false
  }
}
