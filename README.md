# iac-cloudflare
Repository to manage DNS entries in Cloudflare using IaC

## Getting started

To get started, [fork this repository](https://docs.github.com/en/pull-requests/collaborating-with-pull-requests/working-with-forks/fork-a-repo).
Then, depending on your preferred setup, the following configuration has to be set:

### GitHub Secrets (GitHub Action workflows)

If you are using the provided GitHub Actions, make sure the following variables are set as secrets:

- *CLOUDFLARE_API_TOKEN*: Token to authenticate with the Cloudflare API. Should be considered highly sensitive. For more details see [here](https://developers.cloudflare.com/fundamentals/api/get-started/create-token/).

Provision the GitHub Actions identities and repository secrets locally with the Terraform configuration in `.bootstrap`:

```bash
bash .bootstrap/bootstrap.sh
```

See [.bootstrap/README.md](.bootstrap/README.md) for the required CLI access, local variables, and Cloudflare API token setup.

### Environment variables (local development)

Deploying through GitHub Actions does not require setting environment variables (this is done as part of the workflow).
*If this is the case, the next section can be skipped!*

Ensure the following environment variables are set.
If you are running deployments in an non-interactive scenario, consider using the configuration tools provided by your CI/CD platform (e.g. [Github secrets](https://docs.github.com/en/actions/security-for-github-actions/security-guides/using-secrets-in-github-actions))

- *CLOUDFLARE_API_TOKEN*: Token to authenticate with the Cloudflare API. Should be considered highly sensitive. For more details see [here](https://developers.cloudflare.com/fundamentals/api/get-started/create-token/).

### tfvars

Finally, create a `variables.tfvars` file when working locally or bring in external configuration dynamically as part of your CD to securly configure the different DNS records.

## Sample

The following bash sample let's you test the initial setup (make sure to replace API key and zone name):

```bash
export CLOUDFLARE_API_TOKEN=XXXXXXXXXXXXXXXXXXXXXXX
terraform init
terraform plan -var='dns_records={test={name="test",content="test",type="TXT"}}' -var='zone_name=sample.com'
```

## Provider lock file

`.terraform.lock.hcl` pins the provider versions, so the plan on a pull request and the apply on `main` use the same ones. The workflow doesn't change it (`terraform init -lockfile=readonly`): if a provider was added or removed without updating the file, **Terraform Init** fails with "Provider dependency changes detected". Run `terraform init` locally (`terraform init -upgrade` to also update the providers) and commit the changed file.

## Fullstack applications

Fullstack projects are configured through `fullstack_apps`. The root creates one instance of [`modules/fullstack/`](./modules/fullstack) per map entry and passes each project as a single object. The module is split by stack (`identity`, `key_vault`, `frontend`, `backend`, `storage`, `database`, and `auth`). Resource names are derived from each `project_name`; the map key identifies the module instance. The resource group, the Key Vault, and the GitHub Actions identity for `main` are created for every app with a `frontend`, `backend`, `database` or `upload_key` (see `google_play` below); pull requests get an identity of their own with `frontend`. These five feature switches default to `true`:

- `frontend` creates a Static Web App, its optional custom domain, and a Key Vault. The Key Vault is also created when `backend = true` so the Function App can access secrets.
- `backend` creates a Linux Function App, its user-assigned identity, and a Storage Account. When the frontend and its custom domain are configured, the Function App receives `FRONTEND_URL` set to that HTTPS URL.
- `storage` creates a private data container in that account (requires `backend = true`).
- `database` creates a Supabase project with a Terraform-generated database password. A new value for `database_password_rotation` (e.g. the date) replaces the password in place: the project and its data stay. The Function App can't reach the database for a few minutes meanwhile, so do it at a quiet time.
- `auth` creates an Auth0 SPA client (only with a `frontend`) and an API whose audience is the backend custom URL, with a `read:api` permission granted to users with the `user` role (requires `frontend = true` or `android`, `backend = true`, and `custom_domain`). New signups receive the `user` role through a tenant-wide Auth0 post-registration Action.

An app's secrets are all in one Key Vault, and each identity can only read the ones it needs, listed in [`modules/fullstack/key_vault_access.tf`](./modules/fullstack/key_vault_access.tf):

| Identity | Used by | Reads |
| --- | --- | --- |
| `id-<project>-github` | Workflows on `main` | What the app is built and deployed with, `database-url` and the Android test key included |
| `id-<project>-github-pr` | Pull requests | What a preview of the frontend needs |
| `id-<project>-release` | The GitHub environment `release` | The Android upload key, and what a release is built with |
| `id-<project>-function` | The running backend | The secrets its app settings refer to |

A workflow that needs another secret needs an entry there first. Don't give any of them a role on the whole Key Vault: it would include every secret, the upload key too. Older, wider access that still has to go is tracked in [#81](https://github.com/davidzenisu/iac-tf/issues/81).

A sixth setting, `android`, is off by default. Set it to an object with the app's `app_id` to turn it on. It creates the key that signs the app's Android **test** builds and stores it in the app's Key Vault as `android-test-keystore`: a base64-encoded PKCS12 keystore with the alias `test` and the password `android` (not a secret: the Key Vault is what protects the key). Terraform keeps the key in its state, like the database password, so it knows its fingerprint. Replacing `tls_private_key.android_test` makes a new key; installed test builds then have to be uninstalled before the next one. It isn't meant for Play Store releases, which have a key of their own (see `google_play` below).

With `auth`, `android` also creates a native Auth0 client for the app and stores its client id in the Key Vault as `auth0-android-client-id`. The app signs in through `https://<login domain>/android/<app_id>/callback`, which Android only hands to an app signed with the test key or with a key listed in `sha256_cert_fingerprints`; Auth0 publishes the list on the login domain as `/.well-known/assetlinks.json`. Terraform adds the test key's fingerprint by itself. Google's keys, for the app from Google Play, need theirs added. The app's API then allows refresh tokens, so players stay signed in for up to a year, or until they stay away for 30 days.

Setting `google_play` in `android` lets the app's GitHub Actions publish it on Google Play. It creates a Google service account that jobs may impersonate without a stored key (Workload Identity Federation) and invites it to the Play Console. `google_play = {}` is enough to start; its settings are:

- `play_app_id` gives the service account access to the app. An app has to be created in the Play Console by hand, and access to one that doesn't exist fails the whole apply, so leave it out until then. It's what Google Play calls the app: until it's first published (the closed test counts), the number in its Play Console URL (`.../app/<number>/...`, needs the `googleplay` provider 0.7.2 or later), afterwards its package name.
- `github_environments` are the repository's GitHub environments whose jobs may impersonate the service account, by default only `release`.
- `admin` gives it full control of the app, including who else has access, instead of only what releases need.
- `upload_key` adds what else the release workflow needs:
  - The **upload key** in the app's Key Vault, as `android-upload-keystore`: like the test key, a base64-encoded PKCS12 keystore, with the alias `upload` and the password `android`, but made in an ephemeral resource and written once, so it's in neither the state nor the plan. The key that signs what players install is Google's (Play App Signing), so a lost or leaked upload key can be replaced: raise `value_wo_version` in `modules/fullstack/android_release.tf`, then the owner of the Play Console account asks for an upload key reset with the new certificate.
  - How to sign in to Google, as `google-workload-identity-provider` and `google-service-account`.
  - An identity (`id-<project>-release`) that may read these and the settings the app is built with. Only jobs of the GitHub environment `release` may use it.

The whole process, with every manual step, is described in [docs/android-release.md](./docs/android-release.md). Google signs an app with several keys, a post-quantum one included; each needs its fingerprint in `sha256_cert_fingerprints`.

An app that's only on Android turns `frontend` off, and keeps the switches its backend needs: its `custom_domain` then only names the API, `api.<custom_domain>.<zone_name>`. One without a backend turns all five off. It then gets no Azure resources, and no key for test builds, unless it sets `upload_key`.

With `auth0_custom_domain` set (e.g. `auth`), the apps sign in through an Auth0 custom domain on the zone (`auth.<zone_name>`) instead of the tenant domain. Terraform creates the custom domain with Auth0-managed certificates, its CNAME in Cloudflare (DNS only, not proxied), and waits for Auth0 to verify it; then every app's `auth0-domain` Key Vault secret and backend `AUTH0_DOMAIN`/`AUTH0_ISSUER` switch to it. Auth0's session cookie is then first-party for apps on the same zone, so silent token renewal also works in browsers that block third-party cookies (Brave, Safari). Auth0 only allows a custom domain on tenants with a credit card on file (as of November 2026), also on the free plan, where nothing is charged: add one in the [Auth0 Dashboard](https://manage.auth0.com/) before applying (**Branding → Custom Domains** asks for it), or creating the domain fails. Google and GitHub logins also need the custom domain's callback (`https://auth.<zone_name>/login/callback`) registered with each provider; neither offers an API for that, so it has to be added by hand in their web consoles before applying (see [`.bootstrap/README.md`](./.bootstrap/README.md)). Without it, the provider rejects every login through the custom domain. Tokens carry the domain they were issued through as their issuer, so a frontend has to be redeployed after the switch to pick up the new `auth0-domain`; until then its sign-ins are rejected, and players signed in before sign in once more.

Google and GitHub social logins are deployed when their credentials are available. Before planning, the workflow loads the `auth0-<provider>-client-id` and `auth0-<provider>-client-secret` secrets from the bootstrap Key Vault (see [`.bootstrap/README.md`](./.bootstrap/README.md)) into the `auth0_<provider>_client_id`/`_client_secret` variables; secrets that don't exist leave their variables unset. A provider whose client id and secret are set is configured as an Auth0 connection; each fullstack app with `auth = true` receives the connection IDs through `auth0_connection_ids` and enables them for its own SPA and docs clients; providers without credentials are not deployed.

New Auth0 tenants come with a `google-oauth2` connection that uses Auth0's developer keys. Because connection names are unique, Terraform can't create its own Google connection while that one exists. Instead of deleting it (which would also delete every user who signed in with it), set its ID in `production.tfvars` so Terraform imports it on the next apply:

```hcl
auth0_google_connection_id = "con_XXXXXXXXXXXXXXXX"
```

The import only runs while the Google client id and secret are set, so the connection is part of the configuration. Once imported, the setting has no further effect and can stay or be removed. Terraform then manages the connection's credentials and scopes; apps enabled on it outside Terraform stay enabled. From then on, removing the Google credentials would make Terraform delete the connection, and with it every user who signed in with Google.

To find the connection ID in the [Auth0 Dashboard](https://manage.auth0.com/):

1. Go to **Authentication → Social** and open the **google-oauth2** connection.
2. Copy the ID from the browser's address bar. The URL ends in `/connections/social/con_XXXXXXXXXXXXXXXX/settings`; the `con_…` part is the connection ID.

Alternatively, with the Auth0 CLI (installed in the dev container): `auth0 api get "connections?strategy=google-oauth2&fields=id,name"`.

The Auth0 login page shows each app's `display_name` ("continue to <display_name>"); without it, the client name `spa-<project_name>` is shown. Tenant-wide branding of the login pages (tenant name, logo, and button and background colors) is set through `auth0_branding`: the tenant name on the tenant, the logo and colors as a Universal Login theme (`auth0_branding_theme`), whose other settings keep Auth0's defaults. The theme replaces the `auth0_branding` resource, which also reads the custom page template: with a custom domain, the free plan answers that with "402 Payment Required" and every plan fails. The favicon (`favicon_url`) is no longer applied; the one set before stays in Auth0:

```hcl
auth0_branding = {
  friendly_name         = "Example"
  logo_url              = "https://example.com/logo.png"
  primary_color         = "#635BFF"
  page_background_color = "#F5F5F5"
}
```

Additional API permissions can be defined per app through `auth0_permissions`, a map from permission name to an object with an optional `description`. They are created on the app's API but not assigned to any role.

With `auth0_delete_users = true`, the backend can delete Auth0 users, so users can delete their account. It uses a machine-to-machine client with only `delete:users`, which all apps share, through the app settings `AUTH0_MANAGEMENT_DOMAIN`, `AUTH0_MANAGEMENT_CLIENT_ID` and `AUTH0_MANAGEMENT_CLIENT_SECRET`. Auth0 can't limit it to the app's own users: it may delete any user of the tenant.

An app with `auth` and a `backend` also gets an Auth0 client to log in with on the backend's API docs (`AUTH0_DOCS_CLIENT_ID`). Turn it off with `auth0_docs_login = false` if the backend doesn't use it: an Auth0 tenant only has room for a limited number of clients, and a plan doesn't show that it's full.

For example:

```hcl
zone_name = "example.com"

fullstack_apps = {
  storefront = {
    project_name             = "storefront"
    location                 = "westeurope"
    github_subject_claim     = "repo:example-org@123456/storefront@654321"
    custom_domain            = "shop"
    supabase_organization_id = "your-supabase-organization"
    supabase_region          = "eu-west-1"
    auth0_permissions = {
      "write:orders" = { description = "Create and update orders." }
    }
  }
}
```

Set the provider credentials through `SUPABASE_ACCESS_TOKEN`, `AUTH0_DOMAIN`, `AUTH0_CLIENT_ID`, and `AUTH0_CLIENT_SECRET`. Each module instance exposes its GitHub OIDC client/tenant/subscription identifiers, Auth0 client ID and API audience, and Supabase project ID; the database password is kept in Terraform state and is not output. The Function App receives the Auth0 issuer, audience, and required scope as settings. Its handler must validate RS256 access tokens against those values and require `read:api`; Auth0 resource-server configuration does not enforce checks in application code by itself.

### Connecting an app's repository

An app's workflows need a few values in the settings of the app's own repository (**Settings** → **Secrets and variables** → **Actions**). Terraform doesn't write them, so add them by hand once the app's resources exist:

| Name | Kind | Value | Needed for |
| --- | --- | --- | --- |
| `AZURE_TENANT_ID` | Secret | The Azure tenant | Signing in to Azure |
| `AZURE_SUBSCRIPTION_ID` | Secret | The Azure subscription | Signing in to Azure |
| `AZURE_CLIENT_ID` | Secret | Client ID of `id-<project>-github` | Workflows on `main` |
| `AZURE_KEY_VAULT_NAME` | Secret | Name of the app's Key Vault, `kv-<project>-<suffix>` | Reading the app's secrets |
| `AZURE_PULL_REQUEST_CLIENT_ID` | Variable | Client ID of `id-<project>-github-pr` | Pull requests, once the app's workflow uses it |
| `AZURE_RELEASE_CLIENT_ID` | Variable of the environment `release` | Client ID of `id-<project>-release` | Android releases, only with `upload_key` |

This repository has secrets with some of the same names, created by `.bootstrap`. `AZURE_CLIENT_ID` and `AZURE_KEY_VAULT_NAME` have **other values** there: never copy them to an app. None of the values is a password, as the workflows sign in with federated credentials.

With the Azure CLI and the GitHub CLI signed in (the values are Drawing Duel's, as an example):

```sh
repo=davidzenisu/game-drawing-duel
project=drawing-duel
group="rg-$project"
client_id() { az identity show --resource-group "$group" --name "$1" --query clientId --output tsv; }

gh secret set AZURE_TENANT_ID --repo "$repo" --body "$(az account show --query tenantId --output tsv)"
gh secret set AZURE_SUBSCRIPTION_ID --repo "$repo" --body "$(az account show --query id --output tsv)"
gh secret set AZURE_CLIENT_ID --repo "$repo" --body "$(client_id "id-$project-github")"
gh secret set AZURE_KEY_VAULT_NAME --repo "$repo" --body "$(az keyvault list --resource-group "$group" --query '[0].name' --output tsv)"
gh variable set AZURE_PULL_REQUEST_CLIENT_ID --repo "$repo" --body "$(client_id "id-$project-github-pr")"
```

`az account show` has to show the subscription the app is in; `az account set` changes it. The environment `release` has to exist before its variable: see step 3 of the [release guide](./docs/android-release.md#3-set-up-the-github-environment-).
