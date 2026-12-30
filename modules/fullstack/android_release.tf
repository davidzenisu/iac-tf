# What the app's Google Play releases need. Only jobs in the GitHub environment `release` get in,
# which asks for an approval first. The secrets are in the app's Key Vault, where no other workflow
# can read the upload key (key_vault_access.tf).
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
resource "azurerm_key_vault_secret" "android_upload_key" {
  count = local.android_release ? 1 : 0

  name             = "android-upload-keystore"
  content_type     = "application/x-pkcs12;base64"
  value_wo         = ephemeral.local_command.android_upload_keystore[0].stdout
  value_wo_version = 1
  key_vault_id     = azurerm_key_vault.this[0].id

  depends_on = [time_sleep.key_vault_rbac_propagation]

  lifecycle {
    prevent_destroy = true
  }
}

# How the release workflow signs in to Google
resource "azurerm_key_vault_secret" "google_workload_identity_provider" {
  count = local.android_release ? 1 : 0

  name         = "google-workload-identity-provider"
  value        = var.google.workload_identity_provider
  key_vault_id = azurerm_key_vault.this[0].id

  depends_on = [time_sleep.key_vault_rbac_propagation]
}

resource "azurerm_key_vault_secret" "google_service_account" {
  count = local.android_release ? 1 : 0

  name         = "google-service-account"
  value        = google_service_account.google_play[0].email
  key_vault_id = azurerm_key_vault.this[0].id

  depends_on = [time_sleep.key_vault_rbac_propagation]
}
