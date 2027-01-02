# Lets the backend delete a player's Auth0 user, so players can delete their account, with the client
# all apps share (fullstack_auth0_delete_users.tf in the root)
locals {
  auth0_delete_users = var.fullstack_app.auth0_delete_users && var.fullstack_app.auth && var.fullstack_app.backend
}

resource "azurerm_key_vault_secret" "auth0_management_client_secret" {
  count = local.auth0_delete_users ? 1 : 0

  name         = "auth0-management-client-secret"
  value        = var.auth0_delete_users_client.client_secret
  key_vault_id = azurerm_key_vault.this[0].id

  depends_on = [time_sleep.key_vault_rbac_propagation]
}
