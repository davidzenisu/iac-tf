# Lets the backends delete an Auth0 user, so users can delete their account. The client may do nothing
# else, but it may delete any user of the tenant. A client per app couldn't be limited further, and the
# tenant only has room for a few: so the apps share one, and its secret.
locals {
  auth0_delete_users = anytrue([
    for app in values(var.fullstack_apps) : app.auth0_delete_users && app.auth && app.backend
  ])
}

resource "auth0_client" "delete_users" {
  count = local.auth0_delete_users ? 1 : 0

  name     = "Account deletion"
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
  audience  = "https://${data.auth0_tenant.fullstack[0].domain}/api/v2/"
  scopes    = ["delete:users"]
}

# It was Drawing Duel's own
moved {
  from = module.fullstack["drawing-duel"].auth0_client.delete_users[0]
  to   = auth0_client.delete_users[0]
}

moved {
  from = module.fullstack["drawing-duel"].auth0_client_credentials.delete_users[0]
  to   = auth0_client_credentials.delete_users[0]
}

moved {
  from = module.fullstack["drawing-duel"].auth0_client_grant.delete_users[0]
  to   = auth0_client_grant.delete_users[0]
}
