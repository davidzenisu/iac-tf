resource "azurerm_resource_group" "this" {
  count = local.uses_azure ? 1 : 0

  name     = "rg-${var.fullstack_app.project_name}"
  location = var.fullstack_app.location
}

resource "azurerm_user_assigned_identity" "github" {
  count = local.uses_azure ? 1 : 0

  name                = "id-${var.fullstack_app.project_name}-github"
  location            = azurerm_resource_group.this[0].location
  resource_group_name = azurerm_resource_group.this[0].name
}

resource "azurerm_federated_identity_credential" "github_main" {
  count = local.uses_azure ? 1 : 0

  name                      = "gh-branch-main"
  audience                  = ["api://AzureADTokenExchange"]
  issuer                    = "https://token.actions.githubusercontent.com"
  user_assigned_identity_id = azurerm_user_assigned_identity.github[0].id
  subject                   = "${var.fullstack_app.github_subject_claim}:ref:refs/heads/main"
}

# Only for the previews of a frontend. Remove it once the workflows sign in with the pull requests' own
# identity below
resource "azurerm_federated_identity_credential" "github_pull_request" {
  count = var.fullstack_app.frontend ? 1 : 0

  name                      = "gh-pullrequest"
  audience                  = ["api://AzureADTokenExchange"]
  issuer                    = "https://token.actions.githubusercontent.com"
  user_assigned_identity_id = azurerm_user_assigned_identity.github[0].id
  subject                   = "${var.fullstack_app.github_subject_claim}:pull_request"
}

# Pull requests run code nobody has reviewed yet: with an identity of their own, they only reach what
# a preview of the frontend needs
resource "azurerm_user_assigned_identity" "github_pull_request" {
  count = var.fullstack_app.frontend ? 1 : 0

  name                = "id-${var.fullstack_app.project_name}-github-pr"
  location            = azurerm_resource_group.this[0].location
  resource_group_name = azurerm_resource_group.this[0].name
}

resource "azurerm_federated_identity_credential" "github_pull_request_own" {
  count = var.fullstack_app.frontend ? 1 : 0

  name                      = "gh-pullrequest"
  audience                  = ["api://AzureADTokenExchange"]
  issuer                    = "https://token.actions.githubusercontent.com"
  user_assigned_identity_id = azurerm_user_assigned_identity.github_pull_request[0].id
  subject                   = "${var.fullstack_app.github_subject_claim}:pull_request"
}
