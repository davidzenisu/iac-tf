# The key the app's Android test builds are signed with: always the same one, so a new build
# installs over an older one. Not for Play Store releases.
#
# Terraform keeps the key in its state, so it knows its fingerprint, which the sign-in needs
# (auth0_client.android).
locals {
  android_test_key = var.fullstack_app.android != null && local.uses_azure
}

resource "tls_private_key" "android_test" {
  count = local.android_test_key ? 1 : 0

  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_self_signed_cert" "android_test" {
  count = local.android_test_key ? 1 : 0

  private_key_pem       = tls_private_key.android_test[0].private_key_pem
  validity_period_hours = 262800 # 30 years
  allowed_uses          = ["digital_signature"]

  subject {
    common_name = "${var.fullstack_app.project_name} test"
  }
}

# As Auth0 wants it: uppercase pairs with colons. Terraform's own sha256() can't hash the
# certificate's binary form.
data "local_command" "android_test_fingerprint" {
  count = local.android_test_key ? 1 : 0

  command   = "bash"
  arguments = ["-c", "set -euo pipefail; openssl x509 -noout -fingerprint -sha256 | cut -d= -f2 | tr -d '\\n'"]
  stdin     = tls_self_signed_cert.android_test[0].cert_pem
}

# The key and its certificate as the keystore the builds read. Packing them gives a different file
# each time, so it's ephemeral and only written for a new key.
ephemeral "local_command" "android_test_keystore" {
  count = local.android_test_key ? 1 : 0

  command   = "bash"
  arguments = ["-c", "set -euo pipefail; openssl pkcs12 -export -name test -passout pass:android | base64 | tr -d '\\n'"]
  stdin     = "${tls_private_key.android_test[0].private_key_pem_pkcs8}${tls_self_signed_cert.android_test[0].cert_pem}"
}

resource "azurerm_key_vault_secret" "android_test_keystore" {
  count = local.android_test_key ? 1 : 0

  name         = "android-test-keystore"
  content_type = "application/x-pkcs12;base64"
  value_wo     = ephemeral.local_command.android_test_keystore[0].stdout
  # A number made from the certificate: a new key is written by itself
  value_wo_version = parseint(substr(sha256(tls_self_signed_cert.android_test[0].cert_pem), 0, 7), 16)
  key_vault_id     = azurerm_key_vault.this[0].id

  depends_on = [time_sleep.key_vault_rbac_propagation]
}

locals {
  android_sign_in = var.fullstack_app.android != null && var.fullstack_app.auth

  # Where Auth0's Android SDK returns to after signing in and out
  android_callback = local.android_sign_in ? "https://${var.auth0_domain}/android/${var.fullstack_app.android.app_id}/callback" : null
}

resource "auth0_client" "android" {
  count = local.android_sign_in ? 1 : 0

  # Shown on the Auth0 login page ("continue to <name>")
  name        = "${coalesce(var.fullstack_app.display_name, var.fullstack_app.project_name)} for Android"
  app_type    = "native"
  grant_types = ["authorization_code", "refresh_token"]

  # Auth0 requires it for rotating refresh tokens
  oidc_conformant = true

  callbacks           = [local.android_callback]
  allowed_logout_urls = [local.android_callback]

  # Auth0 publishes these as the login domain's assetlinks.json (Android App Links): only an app
  # signed with one of the keys gets the callback, without Android asking which app to open.
  mobile {
    android {
      app_package_name = var.fullstack_app.android.app_id
      sha256_cert_fingerprints = concat(
        data.local_command.android_test_fingerprint[*].stdout,
        var.fullstack_app.android.sha256_cert_fingerprints,
      )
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
