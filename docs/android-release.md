# Releasing an app on Google Play

How an app in `fullstack_apps` gets on Google Play, and how later versions
follow. An **Android release** workflow in the app's own repository builds the
app and publishes it with [fastlane](https://fastlane.tools), with the keys and
access this repository creates. This page has the steps that only work by hand,
in order, then the everyday releases.

It only describes how it's done. What's still to do for an app is tracked in
issues in the app's repository.

The example throughout is Drawing Duel, in
[game-drawing-duel](https://github.com/davidzenisu/game-drawing-duel). These stand for an app's own values:

| Placeholder | Meaning | Drawing Duel |
| --- | --- | --- |
| `<project>` | The app's `project_name` in `production.tfvars` | `drawing-duel` |
| `<app id>` | The Android app's id, `app_id` in `production.tfvars` | `com.luvdav.drawing` |

## How it fits together

| What | Where | Made by |
| --- | --- | --- |
| App signing key: signs what players install | At Google (Play App Signing) | Google, when the app is created |
| Upload key: proves that a bundle is yours | The app's Key Vault (`kv-…`, in the resource group `rg-<project>`), secret `android-upload-keystore` | Terraform (this repository) |
| Test key: signs test builds | The same Key Vault, `android-test-keystore` | Terraform (this repository) |
| Azure access: reads the upload key and the build settings | Identity `id-<project>-release` | Terraform (this repository) |
| Google access: publishes the app | Service account `github-<project>` | Terraform (this repository) |
| Approval before each run | GitHub environment `release` | By hand (step 3) |
| Workflow, lanes, store texts and images | `.github/workflows/android-release.yml`, `frontend/android/fastlane/` | The app's repository |

Azure and Google only let jobs of the GitHub environment `release` in, with
federated credentials: there's no key file or password to keep or renew. Nobody
needs the upload key on their own computer. Among the workflows, only those jobs
can read it: each identity has access to single secrets, not to the whole Key
Vault.

For a new app, start from Drawing Duel's
[workflow](https://github.com/davidzenisu/game-drawing-duel/blob/main/.github/workflows/android-release.yml) and
[fastlane folder](https://github.com/davidzenisu/game-drawing-duel/tree/main/frontend/android/fastlane), and
change the names, the app id and the store texts in them. `fastlane init` and
`fastlane supply init` aren't needed then: the files they would create are
there already.

## First release

Steps marked 👤 only work by hand, in a browser.

### 1. Before you start 👤

- **Developer account**: identity, address, phone number and email verified
  (Play Console → **Settings** → **Developer account**).
- **12 testers**: Google asks personal accounts created after 13 November
  2023 for a closed test with
  [12 testers for 14 days](https://support.google.com/googleplay/android-developer/answer/14151465)
  before publishing to everyone.
- **App id**: it can never change once it's uploaded.
- **Address**: Google shows a developer's contact details on the store page.
  Check which of yours it will show before publishing.

### 2. Create the keys and access

In `production.tfvars`, add `google_play` with the upload key to the app's
`android` settings (what each setting does is in the [README](../README.md#fullstack-applications)):

```hcl
android = {
  app_id = "com.luvdav.drawing"
  google_play = {
    upload_key = true
  }
}
```

Once merged, the Terraform workflow creates everything marked "this repository"
above. Leave `play_app_id` out for now: the app doesn't exist at Google yet, and
Google refuses access to an app that doesn't exist, which fails the whole apply.

### 3. Set up the GitHub environment 👤

1. In the [Azure Portal](https://portal.azure.com), open the resource group
   `rg-<project>` → `id-<project>-release` and copy its **Client ID**. Or with
   the Azure CLI, for Drawing Duel:

   ```sh
   project=drawing-duel
   az identity show --resource-group "rg-$project" --name "id-$project-release" \
     --query clientId --output tsv
   ```

2. In the app's repository, **Settings** → **Environments** → **New
   environment**, named exactly `release`: Azure and Google only let that name
   in.
3. **Required reviewers**: tick it, add yourself and save. Leave **Prevent
   self-review** off, or you can't approve the runs you start.
4. **Deployment branches and tags**: choose **Selected branches and tags**, then
   add a rule for the branch `main`.
5. **Environment variables** → **Add environment variable**:
   `AZURE_RELEASE_CLIENT_ID`, with the client ID from the first step. It isn't
   a secret.

The Key Vault's name and the tenant come from the repository's secrets
`AZURE_KEY_VAULT_NAME` and `AZURE_TENANT_ID`. All the values an app's repository
needs are listed under
[Connecting an app's repository](../README.md#connecting-an-apps-repository).

### 4. Build the first bundle

In the app's repository, **Actions** → **Android release** → **Run workflow** on
`main`, with **build only**. Approve the run, then download the bundle (`.aab`,
in a zip) from its artifacts.

### 5. Create the app and upload it 👤

Google has no API for creating an app, and its first bundle has to be uploaded
in the browser too.

1. [Play Console](https://play.google.com/console) → **Create app**: its name,
   default language, app or game, and free or paid. A free app can't become a
   paid one later.
2. **Test and release** → **Testing** → **Internal testing** → **Create new
   release**. For signing, keep the **Google-generated key**.
3. Upload the `.aab`, save, and add yourself to a list of testers.
4. Note the number in the page's address, `…/app/<number>/…`: that's what Google
   calls the app until it's first published.
5. Open the app signing page (in the release's app integrity settings; the menu
   has moved a few times) and **download or copy all fingerprints**. Take the
   **SHA-256** of every app signing key, not the upload key's. A new app has
   [three](https://support.google.com/googleplay/android-developer/answer/9842756):
   a classical and a post-quantum one for Android 17 and later, and another
   classical one for older versions. The page itself doesn't list the last one,
   only the download does.

   To check them against the app: **App bundle explorer** → the version →
   **Downloads** → **Archived APK** (small, and signed with the same keys), then
   `apksigner verify --print-certs <file>.apk`, from the Android SDK's build tools
   37 or later. They're the **V3.0** and both **V3.2** signers' SHA-256 digests.

### 6. Give the workflow access and let the app sign in

In this repository's `production.tfvars`, in the app's `android` settings:

- add `play_app_id = "<number from step 5>"` to `google_play`, which gives the
  workflow access to the app,
- add the fingerprints of all the app signing keys to
  `sha256_cert_fingerprints`, **next to** the test key's. Without the one a phone
  goes by, signing in never returns to the app installed from Google Play.

Once applied, run the workflow with **check access**. New access can take a
while to work; if it's refused, try again later.

### 7. Try it from Google Play

Wait about an hour after the fingerprints were applied: Google keeps the old list
that long, and a phone checks it when the app is installed.

Uninstall any test build first: it's signed with another key, so Android won't
replace it. Install through the internal test's link, then check signing in,
staying signed in after a restart, and whatever behaves differently on a phone
(for Drawing Duel: drawing, sound, and sharing a drawing).

### 8. Fill in the store page and the declarations 👤

The store page's texts and images are files in the app's repository, in
`frontend/android/fastlane/metadata/android/en-US/`:

| File | What |
| --- | --- |
| `title.txt`, `short_description.txt`, `full_description.txt` | At most 30, 80 and 4000 characters |
| `images/icon.png` | 512 × 512 |
| `images/featureGraphic.png` | 1024 × 500, no transparency |
| `images/phoneScreenshots/` | 2 to 8, better 4 or more: portrait 1080 × 1920, no transparency. Shown in the order of their names |
| `images/sevenInchScreenshots/`, `images/tenInchScreenshots/` | Optional, for tablets |

Check them, then upload them with **store listing**. It replaces what was made in
the Play Console, so make later changes in the files too. Drawing Duel takes its
pictures with a test, which can take them again after the app's look changes: see
"Android" in its
[frontend's README](https://github.com/davidzenisu/game-drawing-duel/blob/main/frontend/README.md#android).

Then **Policy** → **App content**. The answers have to fit the app as it is, and
change with it; keep them in an issue in the app's repository (for Drawing Duel:
[game-drawing-duel#706](https://github.com/davidzenisu/game-drawing-duel/issues/706)).

| Declaration | What to think of |
| --- | --- |
| Privacy policy | A public web page, not a PDF |
| Ads | Ads for others, and banners of sponsors too |
| App access | If it needs a sign-in: an account for Google's reviewers that works without a second factor, with something to see in it |
| Content rating | Content made by users, contact between them, random items, and anything that costs real money |
| Target audience | With age groups under 13, the Families policy applies |
| Data safety | Everything the app and its services collect, and why: the sign-in (name, email address, user id), what users make and write, what they do in the app. Also whether it's encrypted on its way, and how to have it deleted |
| Government, finance, health, news | Usually no |

### 9. Closed test, then everyone 👤

1. Set up the closed test's countries and testers in the Play Console, then run
   **promote to closed testing**. Google reviews it first.
2. Let a few testers use it for some days. Unless the developer account needs
   the 12 testers (step 1), this is optional, but it's the last check before
   strangers get the app.
3. Choose the production countries. Then run **promote to production** with a
   rollout of 0.2, watch **Android vitals**, and raise it with **change
   production rollout**.
4. Once published, change `play_app_id` in `production.tfvars` to
   `"<app id>"`: Google now goes by the package name.

## What the app needs before it's published

- A public **privacy policy**, linked in the Play Console and in the app.
- If it has accounts: **deleting your account**, in the app and from a web page.
- If users share what they make: **terms of use** they accept first, **reporting**
  content and users, and **blocking** users.
- If it uses an API: a plan for **old versions**. An installed app isn't always
  the latest, so the API has to keep working for old versions, or tell them to
  update.
- If anything digital is sold: it goes through **Google Play's billing**. A shop on
  the web stays out of the Android app, and so do links to it, also on pages the
  app opens.

## Everyday releases

Run **Android release** on `main` and approve it:

| Choice | What it does |
| --- | --- |
| build only | Builds the signed bundle and keeps it as an artifact for 90 days |
| internal testing | Builds, then publishes to the internal testers within minutes |
| promote to closed testing | Moves the internal build on, without building again |
| promote to production | Moves the closed test's build to a share of the users (**rollout**) |
| change production rollout | Changes that share; 1 is everyone |
| store listing | Uploads the store texts and images |
| check access | Only checks that Google lets the workflow in |

Until the app is first published, Google may answer "Only releases with status
draft may be created on draft app". Then tick **draft**, and send the release off
in the Play Console.

In Drawing Duel's workflow, the version name comes from `frontend/pubspec.yaml`, the build number is the
workflow's run number, and the release notes are the latest version's in
`CHANGELOG.md`, shortened to Google's 500 characters.

## When something goes wrong

- **A bad release**: halt the rollout in the Play Console, then release a fixed
  version. Users can't go back to an older one.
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

  This needs the role Key Vault Secrets User on that secret or the Key Vault. Users notice
  nothing: the app signing key stays the same.
- **Signing in stays in the browser, or ends on a "Not found" page**: the phone
  hasn't verified the link back to the app. The fingerprint of one of the app
  signing keys is missing (step 5), often the one for older Android versions, or
  the app was installed too soon after it was added: reinstall it. The app's
  **Supported web addresses** in Android's settings show no switch once the link
  is verified.
- **"Package not found"**: no bundle was uploaded by hand yet (step 5), or
  `play_app_id` isn't set (step 6) or doesn't match any more (step 9).
- **"Version code has already been used"**: start a new run instead of re-running
  an old one.

## Every year

Google raises the Android version apps have to target, usually by the end of
August; since 31 August 2026 it's Android 16 (API level 36). Flutter apps take it
from Flutter (`flutter.targetSdkVersion`, 36 in Flutter 3.44), so updating Flutter in
time is enough.
