# Releasing Drawing Duel on Google Play

The app is `com.luvdav.drawing`. The **Android release** workflow in
[game-drawing-duel](https://github.com/davidzenisu/game-drawing-duel) builds it and publishes it with
[fastlane](https://fastlane.tools), with the keys and access this repository
creates. This page has the steps that only work by hand, in order, then the
everyday releases. The whole release is tracked in
[game-drawing-duel#702](https://github.com/davidzenisu/game-drawing-duel/issues/702).

Files are in `game-drawing-duel` unless it says otherwise.

## How it fits together

| What | Where | Made by |
| --- | --- | --- |
| App signing key: signs what players install | At Google (Play App Signing) | Google, when the app is created |
| Upload key: proves that a bundle is ours | The app's Key Vault `kv-drawingduel-…`, secret `android-upload-keystore` | Terraform (this repository) |
| Test key: signs the "Android test APK" builds | The same Key Vault, `android-test-keystore` | Terraform (this repository) |
| Azure access: reads the upload key and the build settings | Identity `id-drawing-duel-release` | Terraform (this repository) |
| Google access: publishes the app | Service account `github-drawing-duel` | Terraform (this repository) |
| Approval before each run | GitHub environment `release` | By hand (step 3) |
| Lanes, store texts and images | `frontend/android/fastlane/` | `game-drawing-duel` |

Azure and Google only let jobs of the GitHub environment `release` in, with
federated credentials: there's no key file or password to keep or renew. Nobody
needs the upload key on their own computer. Among
the workflows, only those jobs can read it: each identity has access to single
secrets, not to the whole Key Vault.

`fastlane init` and `fastlane supply init` aren't needed: the files they would
create are there already.

## First release

Steps marked 👤 only work by hand, in a browser.

### 1. Before you start 👤

- **Developer account**: identity, address, phone number and email verified
  (Play Console → **Settings** → **Developer account**).
- **No 12 testers needed**: Google asks personal accounts created after 13 November
  2023 for a closed test with
  [12 testers for 14 days](https://support.google.com/googleplay/android-developer/answer/14151465)
  before publishing to everyone. Ours is a personal one from 2022.
- **App id**: `com.luvdav.drawing` can never change once it's uploaded.
- **Address**: Google shows a developer's contact details on the store page.
  Check which of yours it will show before publishing.

### 2. Create the keys and access

Merge the change to `production.tfvars` that sets `upload_key = true` for
`drawing-duel`. The Terraform workflow creates everything marked "this
repository" above. The service account can't reach the app yet: Google refuses access to an app that doesn't exist.

### 3. Set up the GitHub environment 👤

By hand for now; it's meant to move to Terraform in this repository.

1. In the [Azure Portal](https://portal.azure.com), open the resource group
   `rg-drawing-duel` → `id-drawing-duel-release` and copy its **Client ID**. Or
   with the Azure CLI:

   ```sh
   az identity show --resource-group rg-drawing-duel --name id-drawing-duel-release \
     --query clientId --output tsv
   ```

2. In `game-drawing-duel`, [**Settings** → **Environments**](https://github.com/davidzenisu/game-drawing-duel/settings/environments)
   → **New environment**, named exactly `release`: Azure and Google only let
   that name in.
3. **Required reviewers**: tick it, add yourself and save. Leave **Prevent
   self-review** off, or you can't approve the runs you start.
4. **Deployment branches and tags**: choose **Selected branches and tags**, then
   add a rule for the branch `main`.
5. **Environment variables** → **Add environment variable**:
   `AZURE_RELEASE_CLIENT_ID`, with the client ID from the first step. It isn't
   a secret.

The Key Vault's name and the tenant come from the repository's secrets
`AZURE_KEY_VAULT_NAME` and `AZURE_TENANT_ID`, which are there already. All the
values an app's repository needs are listed under
[Connecting an app's repository](../README.md#connecting-an-apps-repository).

### 4. Build the first bundle

In `game-drawing-duel`, [**Actions** → **Android release**](https://github.com/davidzenisu/game-drawing-duel/actions/workflows/android-release.yml)
→ **Run workflow** on `main`, with **build
only**. Approve the run, then download the bundle (`.aab`, in a zip) from its
artifacts.

### 5. Create the app and upload it 👤

Google has no API for creating an app, and its first bundle has to be uploaded
in the browser too.

1. [Play Console](https://play.google.com/console) → **Create app**: name
   "Drawing Duel", default language English (United States), **Game**, **Free**.
   A free app can't become a paid one later.
2. **Test and release** → **Testing** → **Internal testing** → **Create new
   release**. For signing, keep the **Google-generated key**.
3. Upload the `.aab`, save, and add yourself to a list of testers.
4. Note the number in the page's address, `…/app/<number>/…`: that's what Google
   calls the app until it's first published.
5. Open the app signing page (in the release's app integrity settings; the menu
   has moved a few times) and copy the **SHA-256** fingerprint of the **app
   signing key certificate**. Not the upload key's.

### 6. Give the workflow access and let the app sign in

In this repository's `production.tfvars`, in the `android` settings of
`drawing-duel`:

- add `play_app_id = "<number from step 5>"` to `google_play`, which gives the
  workflow access to the app,
- add the app signing key's fingerprint to `sha256_cert_fingerprints`, **next
  to** the test key's. Without it, signing in never returns to the app
  installed from Google Play.

Once applied, run the workflow with **check access**. New access can take a
while to work; if it's refused, try again later.

### 7. Try it from Google Play

Uninstall the test APK first: it's signed with another key, so Android won't
replace it. Install through the internal test's link, then check signing in,
staying signed in after a restart, drawing, sound, and sharing a drawing.

### 8. Fill in the store page and the declarations 👤

Check the texts, then upload them and the pictures with **store listing**.
They're in `frontend/android/fastlane/metadata/android/en-US/`: title,
descriptions, icon, feature graphic and eight phone screenshots. Tablet
screenshots are optional and not there yet.

The feature graphic and the screenshots are taken from the mockup. After a
change that shows on them, take them again (see "Android" in the
[frontend's README](https://github.com/davidzenisu/game-drawing-duel/blob/main/frontend/README.md#android)),
merge them, and run **store listing** again. What it uploads replaces what was
made in the Play Console, so change it in `game-drawing-duel`.

Then **Policy** → **App content**. Answers that fit the app as it is now; check
them against the app before sending:

| Declaration | Answer |
| --- | --- |
| Privacy policy | The public page (see "What has to be ready") |
| Ads | No |
| App access | Everything needs a sign-in: give Google an account that works without a second factor, and a server to look at (a server only starts with 5 players) |
| Content rating | A game in which users interact and share content they make (drawings, messages). No real money, no gambling. The summons are random but only cost what's earned by playing. Players accept the [terms of use](https://drawing.zeni-su.com/terms), and can report content and block players |
| Target audience | 16 and older: only the age groups 16–17 and 18 and over. That keeps the Families policy out |
| Data safety | See below |
| Government, finance, health, news | No |

**Data safety**: everything is encrypted on its way, nothing is sold or used for
ads. Collected, for the app to work and for accounts:

| Data | Why |
| --- | --- |
| Name, email address, user id | Signing in (Auth0) and the name shown to others |
| Other content made by users | Drawings, titles, prompts, ideas and comments |
| In-app messages | The short messages sent with a hurry |
| App interactions | The game itself: fights, votes, summons, trades |

Deleting the account needs a way in the app and a web address ([#55](https://github.com/davidzenisu/game-drawing-duel/issues/55)).

### 9. Closed test, then everyone 👤

1. Set up the closed test's countries and testers in the Play Console, then run
   **promote to closed testing**. Google reviews it first.
2. Let a few friends play for some days. This is optional for our account, but
   it's the last check before strangers get the app.
3. Choose the production countries. Then run **promote to production** with a
   rollout of 0.2, watch **Android vitals**, and raise it with **change
   production rollout**.
4. Once published, change `play_app_id` in `production.tfvars` to
   `"com.luvdav.drawing"`: Google now goes by the package name.

## What has to be ready before publishing

- [ ] A public **privacy policy**, linked in the Play Console and in the app.
      Draft: [privacy-policy-draft.md](https://github.com/davidzenisu/game-drawing-duel/blob/main/docs/privacy-policy-draft.md) ([#426](https://github.com/davidzenisu/game-drawing-duel/issues/426)).
- [x] **Deleting your account**, in the app and from a web page ([#55](https://github.com/davidzenisu/game-drawing-duel/issues/55)).
- [x] **Reporting content and blocking players**, and accepting terms of use
      before drawing: Google asks for them in apps with content made by users
      ([#707](https://github.com/davidzenisu/game-drawing-duel/issues/707)).
- [x] The **sponsor banner** is gone from the title screen ([#711](https://github.com/davidzenisu/game-drawing-duel/issues/711)).
- [x] **Old versions**: the web app is always the latest, an installed app isn't.
      The API has to keep working for old versions, or tell them to update ([#708](https://github.com/davidzenisu/game-drawing-duel/issues/708)).
- [x] The Android app doesn't **sell anything**: there's no shop yet. Once there is
      one, it stays out of the Android app, and so do links to it, also on pages
      the app opens, like the terms of use ([#424](https://github.com/davidzenisu/game-drawing-duel/issues/424)).

## Everyday releases

Run **Android release** on `main` and approve it:

| Choice | What it does |
| --- | --- |
| build only | Builds the signed bundle and keeps it as an artifact for 90 days |
| internal testing | Builds, then publishes to the internal testers within minutes |
| promote to closed testing | Moves the internal build on, without building again |
| promote to production | Moves the closed test's build to a share of the players (**rollout**) |
| change production rollout | Changes that share; 1 is everyone |
| store listing | Uploads the store texts and images |
| check access | Only checks that Google lets the workflow in |

Until the app is first published, Google may answer "Only releases with status
draft may be created on draft app". Then tick **draft**, and send the release off
in the Play Console.

The version name comes from `frontend/pubspec.yaml`, the build number is the
workflow's run number, and the release notes are the latest version's in
`CHANGELOG.md`, shortened to Google's 500 characters.

## When something goes wrong

- **A bad release**: halt the rollout in the Play Console, then release a fixed
  version. Players can't go back to an older one.
- **The upload key leaked or is lost**: raise `value_wo_version` of
  `android_upload_key` in `modules/fullstack/android_release.tf`. Then the account owner asks for an
  upload key reset on the app signing page, with the new certificate:

  ```sh
  az keyvault secret show --vault-name <Key Vault> --name android-upload-keystore \
    --query value -o tsv | base64 --decode > upload.keystore
  keytool -exportcert -rfc -keystore upload.keystore -storepass android \
    -alias upload -file upload_certificate.pem
  rm upload.keystore
  ```

  This needs the role Key Vault Secrets User on that secret or the Key Vault. Players notice
  nothing: the app signing key stays the same.
- **Signing in opens the browser and stays there**: the app signing key's
  fingerprint is missing in Auth0 (step 6).
- **"Package not found"**: no bundle was uploaded by hand yet (step 5), or
  `play_app_id` isn't set (step 6) or doesn't match any more (step 9).
- **"Version code has already been used"**: start a new run instead of re-running
  an old one.

## Every year

Google raises the Android version apps have to target, usually by the end of
August; since 31 August 2026 it's Android 16 (API level 36). The app takes it from
Flutter (`flutter.targetSdkVersion`, 36 in Flutter 3.44), so updating Flutter in
time is enough.
