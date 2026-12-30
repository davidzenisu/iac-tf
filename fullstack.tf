module "fullstack" {
  for_each = var.fullstack_apps

  source = "./modules/fullstack"

  fullstack_app      = each.value
  auth0_user_role_id = each.value.auth ? auth0_role.user[0].id : null
  auth0_domain       = each.value.auth ? local.auth0_login_domain : null
  zone_name          = var.zone_name
  zone_id            = try(data.cloudflare_zone.this["default"].id, null)

  auth0_connection_ids = { for name, connection in auth0_connection.social : name => connection.id }

  google_play = try(each.value.android.release, false) ? one([
    for key, app in var.android_apps : {
      workload_identity_provider = google_iam_workload_identity_pool_provider.github.name
      service_account            = google_service_account.github_actions[key].email
    } if app.android_app_id == each.value.android.app_id
  ]) : null

  providers = {
    auth0      = auth0
    azurerm    = azurerm
    cloudflare = cloudflare
    local      = local
    random     = random
    supabase   = supabase
    time       = time
  }
}
