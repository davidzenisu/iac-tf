# Who may read which secret of the app's Key Vault. Each identity gets only the secrets it needs, and
# none gets the vault as a whole: that would override these and include the Android upload key.
# Only Terraform itself writes to the vault.
#
# A workflow that needs another secret needs an entry here first.

# Deployments and other workflows on main
resource "azurerm_role_assignment" "github_secrets" {
  for_each = {
    for name, secrets in {
      "android-test-keystore"   = azurerm_key_vault_secret.android_test_keystore
      "api-custom-domain"       = azurerm_key_vault_secret.api_custom_domain
      "auth0-android-client-id" = azurerm_key_vault_secret.auth0_android_client_id
      "auth0-api-audience"      = azurerm_key_vault_secret.auth0_api_audience
      "auth0-client-id"         = azurerm_key_vault_secret.auth0_client_id
      "auth0-domain"            = azurerm_key_vault_secret.auth0_domain
      "database-url"            = azurerm_key_vault_secret.database_url
      "function-app-name"       = azurerm_key_vault_secret.function_app_name
      "swa-name"                = azurerm_key_vault_secret.swa_name
    } : name => secrets[0].resource_versionless_id if length(secrets) > 0
  }

  scope                = each.value
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.github[0].principal_id
}

# Pull requests: only what a preview of the frontend is built and deployed with
resource "azurerm_role_assignment" "github_pull_request_secrets" {
  for_each = {
    for name, secrets in {
      "api-custom-domain"  = azurerm_key_vault_secret.api_custom_domain
      "auth0-api-audience" = azurerm_key_vault_secret.auth0_api_audience
      "auth0-client-id"    = azurerm_key_vault_secret.auth0_client_id
      "auth0-domain"       = azurerm_key_vault_secret.auth0_domain
      "swa-name"           = azurerm_key_vault_secret.swa_name
    } : name => secrets[0].resource_versionless_id if var.fullstack_app.frontend && length(secrets) > 0
  }

  scope                = each.value
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.github_pull_request[0].principal_id
}

# Android releases: jobs in the GitHub environment `release`, the only ones to read the upload key
resource "azurerm_role_assignment" "android_release_secrets" {
  for_each = {
    for name, secrets in {
      "android-upload-keystore"           = azurerm_key_vault_secret.android_upload_key
      "api-custom-domain"                 = azurerm_key_vault_secret.api_custom_domain
      "auth0-android-client-id"           = azurerm_key_vault_secret.auth0_android_client_id
      "auth0-api-audience"                = azurerm_key_vault_secret.auth0_api_audience
      "auth0-domain"                      = azurerm_key_vault_secret.auth0_domain
      "google-service-account"            = azurerm_key_vault_secret.google_service_account
      "google-workload-identity-provider" = azurerm_key_vault_secret.google_workload_identity_provider
    } : name => secrets[0].resource_versionless_id if local.android_release && length(secrets) > 0
  }

  scope                = each.value
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.android_release[0].principal_id
}

# The running backend: the secrets its app settings refer to
resource "azurerm_role_assignment" "function_secrets" {
  for_each = {
    for name, secrets in {
      "auth0-management-client-secret" = azurerm_key_vault_secret.auth0_management_client_secret
      "database-password"              = azurerm_key_vault_secret.supabase_db_password
      "database-url"                   = azurerm_key_vault_secret.database_url
      "function-app-client-id"         = azurerm_key_vault_secret.function_app_client_id
      "storage-account-name"           = azurerm_key_vault_secret.storage_account_name
      "storage-container-name"         = azurerm_key_vault_secret.storage_container_name
    } : name => secrets[0].resource_versionless_id if var.fullstack_app.backend && length(secrets) > 0
  }

  scope                = each.value
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.function[0].principal_id
}
