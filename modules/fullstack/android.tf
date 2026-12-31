# The key the app's Android test builds are signed with: always the same one, so a new build
# installs over an older one. Not for Play Store releases.
#
# Generated anew on every run, but only written with a new value_wo_version. Being ephemeral, it's
# in neither the state nor the plan.
ephemeral "local_command" "android_test_keystore" {
  count = var.fullstack_app.android != null && local.uses_azure ? 1 : 0

  command = "bash"
  arguments = ["-c", <<-SCRIPT
    set -euo pipefail
    umask 077
    dir="$(mktemp -d)"
    trap 'rm -rf "$dir"' EXIT
    openssl req -x509 -newkey rsa:2048 -nodes -sha256 -days 10950 \
      -subj "/CN=${var.fullstack_app.project_name} test" \
      -keyout "$dir/key.pem" -out "$dir/cert.pem" 2>/dev/null
    openssl pkcs12 -export -name test -passout pass:android \
      -inkey "$dir/key.pem" -in "$dir/cert.pem" -out "$dir/test.p12"
    base64 < "$dir/test.p12" | tr -d '\n'
  SCRIPT
  ]
}

resource "azurerm_key_vault_secret" "android_test_keystore" {
  count = var.fullstack_app.android != null && local.uses_azure ? 1 : 0

  name             = "android-test-keystore"
  content_type     = "application/x-pkcs12;base64"
  value_wo         = ephemeral.local_command.android_test_keystore[0].stdout
  value_wo_version = 1
  key_vault_id     = azurerm_key_vault.this[0].id

  depends_on = [time_sleep.key_vault_rbac_propagation]
}

locals {
  android_sign_in = var.fullstack_app.android != null && var.fullstack_app.auth

  # Where Auth0's Android SDK returns to after signing in and out: a link with the app's own scheme
  # (its app id), or an https one (Android App Links). Phones have to verify the latter first, which
  # can fail, also for Google's reviewers.
  android_callbacks = local.android_sign_in ? [
    for scheme in [var.fullstack_app.android.app_id, "https"] :
    "${scheme}://${var.auth0_domain}/android/${var.fullstack_app.android.app_id}/callback"
  ] : []
}

resource "auth0_client" "android" {
  count = local.android_sign_in ? 1 : 0

  # Shown on the Auth0 login page ("continue to <name>")
  name        = "${coalesce(var.fullstack_app.display_name, var.fullstack_app.project_name)} for Android"
  app_type    = "native"
  grant_types = ["authorization_code", "refresh_token"]

  # Auth0 requires it for rotating refresh tokens
  oidc_conformant = true

  callbacks           = local.android_callbacks
  allowed_logout_urls = local.android_callbacks

  # Auth0 publishes these as the login domain's assetlinks.json (Android App Links): only an app
  # signed with one of the keys gets the https callback, without Android asking which app to open.
  mobile {
    android {
      app_package_name         = var.fullstack_app.android.app_id
      sha256_cert_fingerprints = var.fullstack_app.android.sha256_cert_fingerprints
    }
  }

  # Keeps players signed in: up to a year, unless they stay away for 30 days. The leeway lets the
  # app ask again when it lost the answer with the new token.
  refresh_token {
    rotation_type       = "rotating"
    expiration_type     = "expiring"
    token_lifetime      = 31536000
    idle_token_lifetime = 2592000
    leeway              = 60
  }

  jwt_configuration {
    alg = "RS256"
  }
}

# An installed app can't keep a secret: it signs in with PKCE instead.
resource "auth0_client_credentials" "android" {
  count = local.android_sign_in ? 1 : 0

  client_id             = auth0_client.android[0].id
  authentication_method = "none"
}

resource "azurerm_key_vault_secret" "auth0_android_client_id" {
  count = local.android_sign_in ? 1 : 0

  name         = "auth0-android-client-id"
  value        = auth0_client.android[0].client_id
  key_vault_id = azurerm_key_vault.this[0].id

  depends_on = [time_sleep.key_vault_rbac_propagation]
}
