# Lets GitHub Actions sign in to Google without a stored key. Shared by every app; what each may do is
# set up in modules/fullstack/google_play.tf.

data "google_project" "project" {
}

resource "google_project_service" "playdeveloper_api" {
  project = data.google_project.project.project_id
  service = "androidpublisher.googleapis.com"
}

resource "google_project_service" "iam_api" {
  project = data.google_project.project.project_id
  service = "iam.googleapis.com"
}

resource "google_project_service" "iamcredentials_api" {
  project = data.google_project.project.project_id
  service = "iamcredentials.googleapis.com"
}

resource "google_iam_workload_identity_pool" "github" {
  project                   = data.google_project.project.project_id
  workload_identity_pool_id = "github-actions"
  display_name              = "GitHub Actions"
  description               = "Workload Identity Pool for GitHub Actions"

  depends_on = [
    google_project_service.iam_api,
    google_project_service.iamcredentials_api
  ]
}

resource "google_iam_workload_identity_pool_provider" "github" {
  project                            = data.google_project.project.project_id
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-oidc"
  display_name                       = "GitHub Actions OIDC"
  description                        = "OIDC provider for GitHub Actions"

  attribute_mapping = {
    "google.subject"  = "assertion.sub"
    "attribute.actor" = "assertion.actor"
  }

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }

  attribute_condition = "assertion.repository_owner_id == '${var.github_org_id}'"
}
