# The key the app's Android test builds are signed with: always the same one, so a new build
# installs over an older one. Not for Play Store releases.
#
# Generated anew on every run, but only written with a new value_wo_version. Being ephemeral, it's
# in neither the state nor the plan.
ephemeral "local_command" "android_test_keystore" {
  count = var.fullstack_app.android ? 1 : 0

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
  count = var.fullstack_app.android ? 1 : 0

  name             = "android-test-keystore"
  content_type     = "application/x-pkcs12;base64"
  value_wo         = ephemeral.local_command.android_test_keystore[0].stdout
  value_wo_version = 1
  key_vault_id     = azurerm_key_vault.this.id

  depends_on = [time_sleep.key_vault_rbac_propagation]
}
