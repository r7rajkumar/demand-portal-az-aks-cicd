output "resource_group_name" {
  value = module.networking.resource_group_name
}

output "aks_cluster_name" {
  value = module.aks.cluster_name
}

output "aks_oidc_issuer_url" {
  value = module.aks.oidc_issuer_url
}

output "acr_login_server" {
  value = module.acr.acr_login_server
}

output "key_vault_uri" {
  value = module.keyvault.key_vault_uri
}

output "workload_identity_client_id" {
  value = module.acr_bootstrap_identity.workload_identity_client_id
}

output "pipeline_identity_client_id" {
  value = module.acr_bootstrap_identity.pipeline_identity_client_id
}

output "postgres_fqdn" {
  value = module.postgresql.server_fqdn
}
