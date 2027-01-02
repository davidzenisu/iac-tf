variable "fullstack_app" {
  description = "A fullstack project and the cloud resources enabled for it."
  type = object({
    project_name              = string
    location                  = string
    github_subject_claim      = string
    function_runtime_name     = optional(string)
    function_runtime_version  = optional(string)
    function_http_concurrency = optional(number)
    custom_domain             = optional(string)
    frontend                  = optional(bool, true)
    backend                   = optional(bool, true)
    storage                   = optional(bool, true)
    database                  = optional(bool, true)
    auth                      = optional(bool, true)
    android = optional(object({
      app_id                   = string
      sha256_cert_fingerprints = optional(list(string), [])
      google_play = optional(object({
        play_app_id         = optional(string)
        github_environments = optional(set(string), ["release"])
        admin               = optional(bool, false)
        upload_key          = optional(bool, false)
      }))
    }))
    display_name               = optional(string)
    auth0_permissions          = optional(map(object({ description = optional(string) })), {})
    auth0_delete_users         = optional(bool, false)
    auth0_docs_login           = optional(bool, true)
    backend_reads_key_vault    = optional(bool, false)
    supabase_organization_id   = optional(string)
    supabase_region            = optional(string, "eu-west-1")
    database_password_rotation = optional(string)
  })

  validation {
    condition     = !contains(keys(var.fullstack_app.auth0_permissions), "read:api")
    error_message = "auth0_permissions must not redefine the built-in read:api permission."
  }
}

variable "auth0_user_role_id" {
  description = "Tenant-wide Auth0 role ID assigned to new users and authorized for this app's API."
  type        = string
  default     = null

  validation {
    condition     = !var.fullstack_app.auth || var.auth0_user_role_id != null
    error_message = "auth0_user_role_id must be provided when auth is enabled."
  }
}

variable "zone_name" {
  description = "DNS zone suffix for custom frontend domains."
  type        = string
  default     = null
}

variable "zone_id" {
  description = "Cloudflare zone ID used to create custom frontend DNS records."
  type        = string
  default     = null
}

variable "auth0_connection_ids" {
  description = "Auth0 connections to enable for this app's SPA and docs clients, as a map from an arbitrary key (e.g. the provider name) to the connection ID. Only used when auth is enabled."
  type        = map(string)
  default     = {}
}

variable "auth0_delete_users_client" {
  description = "The Auth0 client that may delete users, shared by all apps. Used with auth0_delete_users."
  type = object({
    client_id     = string
    client_secret = string
  })
  default   = null
  sensitive = true
}

variable "auth0_tenant_domain" {
  description = "The Auth0 tenant's own domain, which serves the Management API. Unlike auth0_domain, never a custom domain."
  type        = string
  default     = null
}

variable "auth0_domain" {
  description = "Domain the app signs in through and its tokens are issued by: the Auth0 custom domain, or the tenant domain without one."
  type        = string
  default     = null

  validation {
    condition     = !var.fullstack_app.auth || var.auth0_domain != null
    error_message = "auth0_domain must be provided when auth is enabled."
  }
}

variable "google" {
  description = "Where the app's Google service account is created, and the workload identity pool and provider GitHub Actions sign in through. Only used with android.google_play."
  type = object({
    project_id                 = string
    workload_identity_pool     = string
    workload_identity_provider = string
  })
}
