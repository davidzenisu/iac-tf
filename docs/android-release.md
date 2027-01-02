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
   default language, app or game, and free or paid. Take the language of the store
   texts' folder, **English (United States) – en-US** for `en-US/`, not English
   (United Kingdom). A free app can't become a paid one later.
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
  `sha256_cert_fingerprints` (Terraform adds the test key's by itself). Without the one a phone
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

Everything here is inside the app in the
[Play Console](https://play.google.com/console), not in the overview of all apps.
On a phone, the menu is behind the ☰ at the top left. Google moves and renames
menus now and then: the app's **Dashboard** lists the same tasks under **Set up
your app**, each with a link, and shows which ones are still open.

The answers have to fit the app as it is, and change with it. Keep them in an
issue in the app's repository (for Drawing Duel:
[game-drawing-duel#706](https://github.com/davidzenisu/game-drawing-duel/issues/706)).
Its answers are only the example here: check each one for your own app.

#### Upload the store listing

The store page's texts and images are files in the app's repository, in
`frontend/android/fastlane/metadata/android/en-US/`:

| File | What |
| --- | --- |
| `title.txt`, `short_description.txt`, `full_description.txt` | At most 30, 80 and 4000 characters |
| `images/icon.png` | 512 × 512 |
| `images/featureGraphic.png` | 1024 × 500, no transparency |
| `images/phoneScreenshots/` | 2 to 8, better 4 or more: portrait 1080 × 1920, no transparency. Shown in the order of their names |
| `images/sevenInchScreenshots/`, `images/tenInchScreenshots/` | Optional, for tablets |

Check them, then run the workflow with **store listing**. It replaces what was
made in the Play Console, so make later changes in the files too. Drawing Duel
takes its pictures with a test, which can take them again after the app's look
changes: see "Android" in its
[frontend's README](https://github.com/davidzenisu/game-drawing-duel/blob/main/frontend/README.md#android).

#### Check the store listing and its language

1. **Grow users** → **Store presence** → **Store listings**. If there's only
   **Create default store listing**, tap it: nothing is saved yet.
2. Look at the language at the top. The default has to be the language of the
   files' folder, **English (United States) – en-US** for `en-US/`. With another
   one, the page looks empty, as the files only count as a translation.
3. To change it: **Manage translations** → **Change default language** →
   **English (United States) – en-US**. Don't fill in the empty language by hand.
4. If it then says **Some languages have errors**, the old default is still there
   as an empty translation: **Manage translations** → **Select languages**, untick
   it, keep `en-US`, and **Apply**.
5. Check that the name, both descriptions, the icon, the feature graphic and the
   screenshots are there. Then **Next**, look at the review page, and **Save**.

**Import translations with AI** can be dismissed.

#### Category and contact details

**Grow users** → **Store presence** → **Store settings**. Without them, the app
can't be published. Save each section separately.

| Field | What to enter | Drawing Duel |
| --- | --- | --- |
| App or game, category | What fits best | Game, Casual |
| Tags | Optional: only ones that really fit | |
| Email address | Required, and **public** on the store page | `office@zeni-su.com` |
| Phone number | Optional, and public: can stay empty | Empty |
| Website | Optional, and public | `https://drawing.zeni-su.com` |

#### Declarations: the quick ones

**Monitor and improve** → **Policy and programs** → **App content**. The tab
**Needs attention** lists what's missing. Open each with **Start**, and save it.

| Declaration | What to select | Drawing Duel |
| --- | --- | --- |
| Privacy policy | The address of a public web page, not a PDF | `https://drawing.zeni-su.com/privacy` |
| Ads | Yes with ads for others, banners of sponsors included | No |
| Advertising ID | Yes only if the app or one of its libraries uses it: it then has the permission `com.google.android.gms.permission.AD_ID` | No |
| Government apps | Yes only for apps made for a government | No |
| Financial features | The ones it has, or that it has none | None |
| Health | The ones it has, or that it has none | None |
| News | Yes only for news apps | No |

#### Declarations: app access

May also be called **Sign-in details**. Do it before the target audience, which
can't be saved without it. Google's reviewers need to see the whole app:

1. If everything works without signing in, say so, and go on with the next
   declaration.
2. Otherwise create an account for the reviewers, in a private browser window:
   with email address and password, not with Google or another provider, and
   without a second factor. Use an address you can read, in case it has to be
   confirmed. Sign out and in again to check that nothing else is asked for.
3. Select that **all or some functionality is restricted**, and add instructions:
   a name (such as `Test account`), the email address and the password.
4. Under other instructions, say where to find what needs more than signing in.
   For Drawing Duel:

   ```
   Sign in with the email address and password. No one-time code is needed.
   The game is played with a group of at least 5 players, so this account is already part of a running game. Open it from the start screen.
   ```

5. Make that true **before anything goes to review**: give the account something
   to see and to do. Drawing Duel uses a test session for it, which an admin
   creates with `POST /servers` and `"is_test": true` in the
   [API's docs](https://api.drawing.zeni-su.com/docs), and which two accounts can
   play. Check it once in the Android app.

Keep the account, its password and its data as they are, for later reviews too.
Never write the password into an issue or a repository.

#### Declarations: target audience

1. Tick the age groups the app is for. With one under 13, the
   [Families policy](https://support.google.com/googleplay/android-developer/answer/9893335)
   applies. Drawing Duel: only **16–17** and **18 and over**.
2. If it asks whether the store page could unintentionally appeal to children,
   look at the pictures and texts first. Drawing Duel: **No**.

#### Declarations: content rating

1. **Start questionnaire**, enter an email address (the rating authorities may
   write to it), choose the category, and accept the terms.
2. Answer for what the app **itself** contains. What users make is covered by the
   questions on users sharing content. Which questions come depends on the
   earlier answers.

   | Question | What to think of | Drawing Duel |
   | --- | --- | --- |
   | Violence | Also fights between drawn characters | Yes |
   | – its setting | | Fantastical |
   | – pixelated or childlike style | Childlike means likely to appeal to younger children | No |
   | – reactions to it | How those who are hit react | Unrealistic |
   | – how it's presented | How often it's seen, and from how close. "Referred to" and "implied" only if it's never shown | Often depicted from a distant perspective |
   | – blood or gore | | None |
   | Fear or horror | | No |
   | Sexual content or nudity | | No |
   | Strong language or crude humor | | No |
   | Drugs, alcohol, tobacco | | No |
   | Gambling | Simulated too | No |
   | Users interact or share content | Messages, comments, pictures, names | Yes |
   | Users can report or block others | | Yes, both |
   | Chat moderation | Deciding about reports counts | Yes |
   | Interactions limited to invited friends | | Yes: a server is only joined with its code |
   | Shares the precise location with other users | | No |
   | Nazi symbols or propaganda | | No |
   | Buying digital goods with real money | | No |
   | Random items | Read whether it means any, or only paid ones | Any: yes. Paid: no |

3. **Save** → **Next** → check the summary → **Submit**. Saving alone isn't
   enough: it's done once there's a list of ratings by region.

Don't pick an answer because it sounds nicer: a wrong one can get the app
rejected or removed. Fill in the questionnaire again when the content changes.

#### Declarations: data safety

Parts of it are public on the store page. It covers what the app and its services
collect, and has to match the privacy policy.

1. **Data collection and security**:

   | Question | What to think of | Drawing Duel |
   | --- | --- | --- |
   | Collects or shares user data | Yes as soon as there's a sign-in | Yes |
   | Encrypted in transit | Yes if everything goes over HTTPS | Yes |
   | How accounts are created | Every way to sign up | Username and password, OAuth |
   | Link for deleting the account | A public web page, next to the way in the app | `https://drawing.zeni-su.com/delete-account` |
   | Deleting data without the account | Only Yes if the app offers it | No |

2. **Data types**: tick only what's really collected. Drawing Duel's are the
   example in the next table.
3. **Usage**: for each data type,
   - **Collected**: yes if it leaves the phone. **Shared**: no if only service
     providers get it, who process it for you (hosting, database, sign-in).
   - **Processed ephemerally**: yes only if it's never stored.
   - **Required** or **optional**: optional if users can use the app without
     giving it.
   - **Purpose**: every one that applies. Analytics and advertising only if the
     app does that.

   | Section | Data type | Required | Purpose |
   | --- | --- | --- | --- |
   | Personal info | Name | Required | App functionality, account management |
   | Personal info | Email address | Required | Account management |
   | Personal info | User IDs | Required | App functionality, account management |
   | Messages | Other in-app messages | Optional | App functionality |
   | App activity | App interactions | Required | App functionality |
   | App activity | Other user-generated content | Required | App functionality |

   All of them are collected, not shared, and not processed ephemerally.

4. **Preview**: read it as a user would, then **Save**.

### 9. Closed test, then everyone 👤

#### Set up the closed test

Google has no API for a list of testers by email address, so this is done by
hand, once:

1. On the **Dashboard**, check that every task under **Set up your app** is done
   (**View tasks** if they're folded away).
2. **Test and release** → **Testing** → **Closed testing** → **Manage track** on
   the existing track, **Alpha**. Don't create another one: the workflow uses this
   one.
3. **Countries/regions**: every country a tester's Google Play account is
   registered in, which isn't always where they are. Testers find it in the Play
   Store under **Settings** → **General** → **Account and device preferences**.
   Adding too many does no harm, as only the listed testers get the app.
4. **Testers**: tick the internal test's list, or create one with the addresses
   of the testers' Google accounts. Add an address for feedback, and **Save**.

#### Create the first release by hand

Only this one time. Until the app is first published, Google takes nothing but
drafts from the workflow, and **promote to closed testing** fails with "Only
releases with status draft may be created on draft app". Ticking **draft** doesn't
help once the internal release is rolled out: the workflow then looks for a draft
there, and finds none.

1. In the same track, **Create new release**.
2. **App bundles** → **Add from library**, and select the internal test's latest
   version. Don't upload it again: its version code is taken.
3. **Release notes**: **Copy from a previous release** if it's offered, or a line
   between the language's tags:

   ```
   <en-US>
   First test version.
   </en-US>
   ```

4. **Next**. Errors have to be fixed first. "Your app cannot be published yet.
   Complete the steps listed on the dashboard" means a task is still open there,
   often the category and contact details (step 8). The draft is kept: fix it, then
   **Manage track** → **Edit release** → **Next**.
5. **Save**, or **Start rollout to closed testing**, whichever is shown.
6. **Publishing overview** lists everything that waits for the review: the release,
   its countries, the store listing and the declarations. They belong together, so
   send them all, with **Submit … changes for review**. Google runs quick checks
   first, for up to about 15 minutes, and sends the changes once they pass.

Later versions go there with **promote to closed testing**.

#### Follow the review

**Publishing overview** shows where the changes are:

| What it shows | What it means |
| --- | --- |
| **Changes in review** | Google is still looking at them |
| Still not sent for review | Send them with the button, or fix what the quick checks found |
| Approved and ready to publish | **Managed publishing** is on: publish them with the button there |
| Nothing waiting | They're through and published |

**Submission activity** lists what was sent, with its status. Google also sends an
email, and explains a rejection under **Monitor and improve** → **Policy and
programs** → **Policy status**. Fix what it says and send the changes again.

Plan for several days; Drawing Duel's first review took less than six hours. Until
it's through, leave the reviewers' account and its data alone. For Drawing Duel,
that includes not running `POST /manage/servers/cleanup`, which deletes test
sessions.

"Published" means for that track: after the closed test's review, only the testers
get the app, and its public page stays empty.

#### Switch to the package name

After the first review, Google goes by the app's package name instead of its
number. In `production.tfvars`, change `play_app_id` to `"<app id>"`.

The plan replaces the workflow's access to the app (`googleplay_app_iam`) and
nothing else. So merge it while no **Android release** run is going, and run
**check access** once it's applied. If it's refused, try again a few hours later.

#### Test it with others

1. **Closed testing** → **Manage track** → **Testers** has the link to join, usually
   `https://play.google.com/apps/testing/<app id>`. It can take a few hours until
   the store has the app.
2. Join with an account from the list, check the store page's texts and pictures,
   install the app and sign in.
3. Send the link to the testers. They open it with the Google account that's on
   the list, join, and install the app. Builds that aren't from Google Play have to
   be uninstalled first.
4. Have them try what differs between phones: every way to sign in, staying signed
   in after closing the app, and for Drawing Duel drawing, a fight with sound, and
   sharing a drawing.

How long is up to you, unless the developer account needs the 12 testers for 14
days (step 1). Don't leave the closed test out: the workflow takes the production
build from there, and it's the last check before strangers get the app.

#### Release to everyone

1. **Test and release** → **Production** → **Countries/regions** → **Add
   countries/regions**. They're separate from the closed test's. Think of the
   privacy laws the app is made for, of countries with rules of their own for games
   or children's data, and of how far away the servers are. Drawing Duel starts
   with the EU, Iceland, Liechtenstein, Norway and Switzerland.

   More can be added at any time. In one that's removed, those who have the app
   keep it.
2. Run **promote to production** with a rollout of **1**, not the preset 0.2. Google
   has no [staged rollout](https://support.google.com/googleplay/android-developer/answer/6346149)
   for an app's first release, and refuses it with "The first release on a track
   cannot be staged". So it goes to everyone in the chosen countries: for a careful
   start, choose fewer of them.
3. Check **Publishing overview**, as for the closed test: Google reviews this
   release too. Once it's approved, the app is public, at
   `https://play.google.com/store/apps/details?id=<app id>`. The search can take a
   few hours longer to find it.
4. Watch **Android vitals** for crashes in the first days. A released version can't
   be taken back, only replaced with a newer one.

## What the app needs before it's published

- A public **privacy policy**, linked in the Play Console and in the app.
- If it's made for users in the EU: a **data processing agreement** with every
  service that handles their data. With some it's part of their terms, others want
  it signed: Auth0's is
  [Okta's](https://www.okta.com/legal/trustandcompliance/), signed by them already.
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

Until the app is first published, promoting fails with "Only releases with status
draft may be created on draft app": create that release by hand (step 9). The first
release to production needs a rollout of 1. For updates, start with 0.2, watch
**Android vitals**, and raise it with **change production rollout**.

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
- **The store listing is empty after store listing ran**: the app's default
  language isn't the one of the texts (step 8).
- **"Your app cannot be published yet"**: a task on the app's dashboard is still
  open (step 9).
- **"The first release on a track cannot be staged"**: run **promote to
  production** with a rollout of 1 (step 9).
- **"Version code has already been used"**: start a new run instead of re-running
  an old one.

## Every year

Google raises the Android version apps have to target, usually by the end of
August; since 31 August 2026 it's Android 16 (API level 36). Flutter apps take it
from Flutter (`flutter.targetSdkVersion`, 36 in Flutter 3.44), so updating Flutter in
time is enough.
