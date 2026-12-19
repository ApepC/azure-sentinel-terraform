# ── Module: Log Analytics Workspace ─────────────────────────

resource "azurerm_log_analytics_workspace" "main" {
  name                = "law-${var.prefix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  sku                 = "PerGB2018"
  retention_in_days   = var.retention_days
  tags                = var.tags

  # Cost control — cap ingestion in non-prod. Set to -1 for unlimited.
  daily_quota_gb = var.environment == "prod" ? -1 : 1

  # Azure Monitor Agent signs in with Entra ID, so shared-key access stays off.
  local_authentication_enabled = false
}
