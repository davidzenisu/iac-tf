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

# Access to the app itself, only once it exists on Google Play: access to a missing app fails the
# apply. The permissions are spelled out in two resources rather than chosen in one: the provider
# fails to validate those that aren't literal.
resource "googleplay_app_iam" "release" {
  count = try(local.google_play.play_app_id, null) != null && !try(local.google_play.admin, false) ? 1 : 0

  app_id  = local.google_play.play_app_id
  user_id = googleplay_user.google_play[0].email

  permissions = [
    "CAN_MANAGE_DRAFT_APPS",
    "CAN_MANAGE_PUBLIC_APKS",
    "CAN_MANAGE_PUBLIC_LISTING",
    "CAN_MANAGE_TRACK_APKS",
    # Implied by the ones above
    "CAN_VIEW_APP_QUALITY",
    "CAN_VIEW_NON_FINANCIAL_DATA",
  ]
}

resource "googleplay_app_iam" "admin" {
  count = try(local.google_play.play_app_id, null) != null && try(local.google_play.admin, false) ? 1 : 0

  app_id  = local.google_play.play_app_id
  user_id = googleplay_user.google_play[0].email

  permissions = [
    "CAN_MANAGE_PERMISSIONS",
    "CAN_VIEW_FINANCIAL_DATA"
  ]
}
