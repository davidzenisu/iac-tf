# Lets the backend delete a player's Auth0 user, so players can delete their account. The client may do
# nothing else, but it may delete any user of the tenant, whichever app they signed up for.
locals {
  auth0_delete_users = var.fullstack_app.auth0_delete_users && var.fullstack_app.auth && var.fullstack_app.backend
}

resource "auth0_client" "delete_users" {
  count = local.auth0_delete_users ? 1 : 0

  name     = "${coalesce(var.fullstack_app.display_name, var.fullstack_app.project_name)} account deletion"
  app_type = "non_interactive"

  jwt_configuration {
    alg = "RS256"
  }
}

resource "auth0_client_credentials" "delete_users" {
  count = local.auth0_delete_users ? 1 : 0

  client_id             = auth0_client.delete_users[0].id
  authentication_method = "client_secret_post"
}

resource "auth0_client_grant" "delete_users" {
  count = local.auth0_delete_users ? 1 : 0

  client_id = auth0_client.delete_users[0].id
  audience  = "https://${var.auth0_tenant_domain}/api/v2/"
  scopes    = ["delete:users"]
}

resource "azurerm_key_vault_secret" "auth0_management_client_secret" {
  count = local.auth0_delete_users ? 1 : 0

  name         = "auth0-management-client-secret"
  value        = auth0_client_credentials.delete_users[0].client_secret
  key_vault_id = azurerm_key_vault.this[0].id

  depends_on = [time_sleep.key_vault_rbac_propagation]
}
