output "workload_identity_client_id" {
  value = azurerm_user_assigned_identity.workload.client_id
}

output "workload_identity_principal_id" {
  value = azurerm_user_assigned_identity.workload.principal_id
}

output "workload_identity_id" {
  value = azurerm_user_assigned_identity.workload.id
}

output "pipeline_identity_client_id" {
  value = azurerm_user_assigned_identity.pipeline.client_id
}

output "pipeline_identity_principal_id" {
  value = azurerm_user_assigned_identity.pipeline.principal_id
}

output "pipeline_identity_id" {
  value = azurerm_user_assigned_identity.pipeline.id
}
