# These became optional (local.uses_azure). Terraform would work this out by itself, if it weren't for
# the older moves of the same resources in the root's moved.tf.

moved {
  from = azurerm_resource_group.this
  to   = azurerm_resource_group.this[0]
}

moved {
  from = azurerm_user_assigned_identity.github
  to   = azurerm_user_assigned_identity.github[0]
}

moved {
  from = azurerm_federated_identity_credential.github_main
  to   = azurerm_federated_identity_credential.github_main[0]
}

moved {
  from = azurerm_federated_identity_credential.github_pull_request
  to   = azurerm_federated_identity_credential.github_pull_request[0]
}

moved {
  from = azurerm_key_vault.this
  to   = azurerm_key_vault.this[0]
}

moved {
  from = azurerm_role_assignment.github_key_vault
  to   = azurerm_role_assignment.github_key_vault[0]
}

moved {
  from = azurerm_role_assignment.terraform_key_vault
  to   = azurerm_role_assignment.terraform_key_vault[0]
}

moved {
  from = time_sleep.key_vault_rbac_propagation
  to   = time_sleep.key_vault_rbac_propagation[0]
}

moved {
  from = azurerm_key_vault_secret.resource_group_name
  to   = azurerm_key_vault_secret.resource_group_name[0]
}
