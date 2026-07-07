output "resource_group_name" {
  description = "Resource group hosting Terraform remote state."
  value       = local.tfstate_rg_name
}

output "storage_account_name" {
  description = "Storage account name — must match environments/<env>/backend.tf."
  value       = local.tfstate_sa_name
}

output "container_name" {
  description = "Blob container for Terraform state files."
  value       = local.tfstate_container
}

output "state_blob_key" {
  description = "State blob key for this environment."
  value       = local.state_blob_key
}

output "backend_config_snippet" {
  description = "Copy into environments/<env>/backend.tf if names differ from defaults."
  value       = <<-EOT
    backend "azurerm" {
      resource_group_name  = "${local.tfstate_rg_name}"
      storage_account_name = "${local.tfstate_sa_name}"
      container_name       = "${local.tfstate_container}"
      key                  = "${local.state_blob_key}"
    }
  EOT
}

output "pipeline_bootstrap_identity_client_id" {
  description = "Client ID for the Azure DevOps Workload Identity Federation service connection (first-run bootstrap)."
  value       = local.create_pipeline_identity ? azurerm_user_assigned_identity.pipeline_bootstrap[0].client_id : null
}

output "pipeline_bootstrap_identity_principal_id" {
  description = "Object/principal ID of the bootstrap pipeline managed identity."
  value       = local.create_pipeline_identity ? azurerm_user_assigned_identity.pipeline_bootstrap[0].principal_id : null
}

output "subscription_id" {
  description = "Subscription where bootstrap was applied."
  value       = data.azurerm_subscription.current.subscription_id
}

output "next_steps" {
  description = "Human-readable checklist after bootstrap apply."
  value       = <<-EOT
    1. Create Azure DevOps service connection using client ID: ${local.create_pipeline_identity ? azurerm_user_assigned_identity.pipeline_bootstrap[0].client_id : "(identity not created — set create_pipeline_bootstrap_identity = true)"}
    2. Copy terraform.tfvars.example -> terraform.tfvars in environments/${var.environment}
    3. Run: cd terraform/environments/${var.environment} && terraform init && terraform plan
    4. After first infra apply, the long-lived pipeline identity in rg-demandportal-${var.environment} replaces this bootstrap identity for day-2 operations.
  EOT
}
