module "fullstack" {
  for_each = var.fullstack_apps

  source = "./modules/fullstack"

  fullstack_app       = each.value
  auth0_user_role_id  = each.value.auth ? auth0_role.user[0].id : null
  auth0_domain        = each.value.auth ? local.auth0_login_domain : null
  auth0_tenant_domain = each.value.auth ? data.auth0_tenant.fullstack[0].domain : null
  auth0_delete_users_client = local.auth0_delete_users ? {
    client_id     = auth0_client.delete_users[0].client_id
    client_secret = auth0_client_credentials.delete_users[0].client_secret
  } : null
  zone_name = var.zone_name
  zone_id   = try(data.cloudflare_zone.this["default"].id, null)

  auth0_connection_ids = { for name, connection in auth0_connection.social : name => connection.id }

  google = {
    project_id                 = google_project_service.iam_api.project
    workload_identity_pool     = google_iam_workload_identity_pool.github.name
    workload_identity_provider = google_iam_workload_identity_pool_provider.github.name
  }

  providers = {
    auth0      = auth0
    azurerm    = azurerm
    cloudflare = cloudflare
    google     = google
    googleplay = googleplay
    local      = local
    random     = random
    supabase   = supabase
    time       = time
    tls        = tls
  }
}
