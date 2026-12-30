# Access to Google Play for the app's GitHub Actions: a Google service account that the jobs of the
# chosen GitHub environments may impersonate, without a stored key.
locals {
  google_play = try(var.fullstack_app.android.google_play, null)
}

resource "google_service_account" "google_play" {
  count = local.google_play != null ? 1 : 0

  project      = var.google.project_id
  account_id   = "github-${var.fullstack_app.project_name}"
  display_name = "GitHub Actions Workload Identity Federation for ${var.fullstack_app.project_name}"
}

resource "google_service_account_iam_member" "google_play" {
  for_each = local.google_play != null ? local.google_play.github_environments : toset([])

  service_account_id = google_service_account.google_play[0].name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principal://iam.googleapis.com/${var.google.workload_identity_pool}/subject/${var.fullstack_app.github_subject_claim}:environment:${each.key}"
}

resource "googleplay_user" "google_play" {
  count = local.google_play != null ? 1 : 0

  email = google_service_account.google_play[0].email

  global_permissions = [
    "CAN_VIEW_NON_FINANCIAL_DATA_GLOBAL"
  ]
}

# The app has to exist on Google Play: access to a missing app fails the apply
resource "googleplay_app_iam" "admin" {
  count = local.google_play != null ? 1 : 0

  app_id  = var.fullstack_app.android.app_id
  user_id = googleplay_user.google_play[0].email

  permissions = [
    "CAN_MANAGE_PERMISSIONS",
    "CAN_VIEW_FINANCIAL_DATA"
  ]
}
