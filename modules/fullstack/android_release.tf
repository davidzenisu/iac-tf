# What the app's Google Play releases need, kept apart from the rest: only jobs in the GitHub
# environment `release` get in, which asks for an approval first. The app's other workflows
# (pull requests included) read its Key Vault, but not this one.
locals {
  android_release = try(local.google_play.upload_key, false)
}

resource "azurerm_user_assigned_identity" "android_release" {
  count = local.android_release ? 1 : 0

  name                = "id-${var.fullstack_app.project_name}-release"
  location            = azurerm_resource_group.this[0].location
  resource_group_name = azurerm_resource_group.this[0].name
}

resource "azurerm_federated_identity_credential" "android_release" {
  count = local.android_release ? 1 : 0

  name                      = "gh-environment-release"
  audience                  = ["api://AzureADTokenExchange"]
  issuer                    = "https://token.actions.githubusercontent.com"
  user_assigned_identity_id = azurerm_user_assigned_identity.android_release[0].id
  subject                   = "${var.fullstack_app.github_subject_claim}:environment:release"
}

resource "azurerm_key_vault" "android_release" {
  count = local.android_release ? 1 : 0

  name                = "kvr-${substr(replace(var.fullstack_app.project_name, "-", ""), 0, 13)}-${local.suffix}"
  location            = azurerm_resource_group.this[0].location
  resource_group_name = azurerm_resource_group.this[0].name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  sku_name            = "standard"

  rbac_authorization_enabled = true
  purge_protection_enabled   = true
  soft_delete_retention_days = 90
}

resource "azurerm_role_assignment" "android_release_key_vault" {
  count = local.android_release ? 1 : 0

  scope                = azurerm_key_vault.android_release[0].id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.android_release[0].principal_id
}

resource "azurerm_role_assignment" "terraform_android_release_key_vault" {
  count = local.android_release ? 1 : 0

  scope                = azurerm_key_vault.android_release[0].id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = data.azurerm_client_config.current.object_id
}

resource "time_sleep" "android_release_rbac_propagation" {
  count = local.android_release ? 1 : 0

  create_duration = "30s"

  triggers = {
    role_assignment_id = azurerm_role_assignment.terraform_android_release_key_vault[0].id
  }
}

# The upload key: proves to Google Play that a bundle comes from us. Google signs what players
# install with a key of its own (Play App Signing), so a lost or leaked upload key can be reset.
#
# Generated anew on every run, but only written with a new value_wo_version. Being ephemeral, it's
# in neither the state nor the plan.
ephemeral "local_command" "android_upload_keystore" {
  count = local.android_release ? 1 : 0

  command = "bash"
  arguments = ["-c", <<-SCRIPT
    set -euo pipefail
    umask 077
    dir="$(mktemp -d)"
    trap 'rm -rf "$dir"' EXIT
    openssl req -x509 -newkey rsa:4096 -nodes -sha256 -days 10950 \
      -subj "/CN=${var.fullstack_app.project_name} upload" \
      -keyout "$dir/key.pem" -out "$dir/cert.pem" 2>/dev/null
    openssl pkcs12 -export -name upload -passout pass:android \
      -inkey "$dir/key.pem" -in "$dir/cert.pem" -out "$dir/upload.p12"
    base64 < "$dir/upload.p12" | tr -d '\n'
  SCRIPT
  ]
}

# Raising value_wo_version replaces the key: Google Play then rejects uploads until the account
# owner has asked for an upload key reset with the new certificate (see README).
resource "azurerm_key_vault_secret" "android_upload_keystore" {
  count = local.android_release ? 1 : 0

  name             = "android-upload-keystore"
  content_type     = "application/x-pkcs12;base64"
  value_wo         = ephemeral.local_command.android_upload_keystore[0].stdout
  value_wo_version = 1
  key_vault_id     = azurerm_key_vault.android_release[0].id

  depends_on = [time_sleep.android_release_rbac_propagation]

  lifecycle {
    prevent_destroy = true
  }
}

locals {
  # Where the release workflow finds its access to Google Play, and the settings the app is built with
  android_release_settings = local.android_release ? merge(
    {
      "google-workload-identity-provider" = var.google.workload_identity_provider
      "google-service-account"            = google_service_account.google_play[0].email
    },
    local.android_sign_in ? {
      "auth0-domain"            = var.auth0_domain
      "auth0-android-client-id" = auth0_client.android[0].client_id
      "auth0-api-audience"      = local.api_audience
      "api-custom-domain"       = "https://api.${var.fullstack_app.custom_domain}.${var.zone_name}"
    } : {}
  ) : {}
}

resource "azurerm_key_vault_secret" "android_release_settings" {
  for_each = local.android_release_settings

  name         = each.key
  value        = each.value
  key_vault_id = azurerm_key_vault.android_release[0].id

  depends_on = [time_sleep.android_release_rbac_propagation]
}
