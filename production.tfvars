zone_name = "zeni-su.com"

dns_records = {
  "github" = {
    name    = "github"
    content = "davidzenisu.github.io"
    type    = "CNAME"
  }
  "grades" = {
    name    = "grades"
    content = "zealous-forest-0c694b103.3.azurestaticapps.net"
    type    = "CNAME"
  }
  "bluesky" = {
    name    = "_atproto.david"
    content = "did=did:plc:33zzvayo7qynpcba2varefbq"
    type    = "TXT"
  }
  "easyname" = {
    name    = "easyname4a8eec77f5b90b72"
    content = "www.easyname.com"
    type    = "CNAME"
  }
}

static_web_apps = {
  "portfolio" = {
    name                 = "stapp-zenisu-portfolio"
    resource_group_name  = "rg-zenisu-portfolio"
    location             = "westeurope"
    github_subject_claim = "repo:davidzenisu@32648667/page-portfolio-littlelink@1338235825"
    custom_domain        = "david"
  }
  "events" = {
    name                 = "stapp-zenisu-events"
    resource_group_name  = "rg-zenisu-events"
    location             = "westeurope"
    github_subject_claim = "repo:davidzenisu@32648667/page-form-collections@1039886512"
    custom_domain        = "events"
  }
  "radio-guesser" = {
    name                 = "stapp-zenisu-radio-guesser"
    resource_group_name  = "rg-zenisu-radio-guesser"
    location             = "westeurope"
    github_subject_claim = "repo:davidzenisu@32648667/game-radio-guesser@1086371762"
    custom_domain        = "radio"
  }
  "gods-pet" = {
    name                 = "stapp-zenisu-gods-pet"
    resource_group_name  = "rg-zenisu-gods-pet"
    location             = "westeurope"
    github_subject_claim = "repo:davidzenisu@32648667/game-gods-pet@1014907206"
    custom_domain        = "gods"
  }
}

github_org_id = "32648667"

play_store_developer_id = "6400912963140305270"

# Placeholder branding values; replace them before merging
auth0_branding = {
  friendly_name         = "Ovid Games"
  logo_url              = "https://david.zeni-su.com/images/avatar.png"
  favicon_url           = "https://david.zeni-su.com/images/avatar.png"
  primary_color         = "#635BFF"
  page_background_color = "#F5F5F5"
}

fullstack_apps = {
  # Only the Android app; its website is in static_web_apps
  "game-gods-pet" = {
    project_name         = "game-gods-pet"
    location             = "westeurope"
    github_subject_claim = "repo:davidzenisu@32648667/game-gods-pet@1014907206"
    frontend             = false
    backend              = false
    storage              = false
    database             = false
    auth                 = false
    android = {
      app_id = "com.luvdav.godspet"
      google_play = {
        play_app_id         = "com.luvdav.godspet"
        github_environments = ["pr", "main", "release"]
        admin               = true
      }
    }
  }
  "drawing-duel" = {
    project_name             = "drawing-duel"
    location                 = "westeurope"
    github_subject_claim     = "repo:davidzenisu@32648667/game-drawing-duel@1361817871"
    function_runtime_name    = "python"
    function_runtime_version = "3.14"
    # 16 requests per instance instead of Python's default 1: the sign-in
    # burst and sketch downloads share warm instances. Each instance's
    # database pool (10 + 20 overflow) covers them.
    function_http_concurrency = 16
    custom_domain             = "drawing"
    display_name              = "Drawing Duel"
    android = {
      app_id = "com.luvdav.drawing"
      google_play = {
        play_app_id = "com.luvdav.drawing"
        upload_key  = true
      }
      sha256_cert_fingerprints = [
        # The test key's (android-test-keystore)
        "48:9F:4D:CB:DC:54:22:69:C8:8D:CA:02:3A:61:8F:8D:98:CB:87:90:3A:D9:16:CA:50:AD:6B:CB:74:BF:0B:3F",
        # Google's app signing keys' (Play App Signing), for the app from Google Play:
        # Android 16 and earlier. Only in the Play Console's download of all fingerprints
        "4E:6D:F3:CC:66:62:F3:D8:43:9C:C2:22:8B:49:D5:EA:A0:BC:01:13:3F:2A:AE:DA:4D:CF:3D:29:AA:0B:D6:15",
        # Android 17 and later, classical
        "42:1D:E4:68:C7:CF:8E:0C:2F:AF:3B:AF:FA:6E:EF:EE:60:FC:51:08:8A:4E:CE:79:DE:4F:AE:45:CF:96:FE:FD",
        # Android 17 and later, post-quantum
        "50:62:E1:6D:E0:EA:6E:3A:1D:FF:06:9B:08:DC:5E:3C:9C:45:ED:55:19:3D:9A:60:C2:72:98:AF:67:01:91:5B",
      ]
    }
    supabase_organization_id   = "htvllqfeppqjdwgdbkuj" #Slug only
    database_password_rotation = "2026-12-28"
    auth0_delete_users         = true # Players can delete their account
    auth0_permissions = {
      "edit:content"   = { description = "Access the prompt and title pregenerated contents" }
      "manage:servers" = { description = "Manage servers" }
    }
  }
  # Only on Android, with a backend at api.walking.zeni-su.com
  "walking-gacha" = {
    project_name              = "walking-gacha"
    location                  = "westeurope"
    github_subject_claim      = "repo:davidzenisu@32648667/game-walking-gacha@1521573864"
    function_runtime_name     = "python"
    function_runtime_version  = "3.14"
    function_http_concurrency = 16
    custom_domain             = "walking"
    display_name              = "Walking Gacha"
    frontend                  = false
    storage                   = false
    android = {
      app_id = "com.luvdav.walkinggacha"
      # Add the test key's fingerprint (sha256_cert_fingerprints) after the first apply: until then,
      # signing in can't return to the app
    }
    supabase_organization_id = "htvllqfeppqjdwgdbkuj" #Slug only
    auth0_delete_users       = true                   # Players can delete their account
  }
}

auth0_google_connection_id = "con_WeZqT0YKtzkZ8MOq"

# Sign in through auth.zeni-su.com: first-party cookies for drawing.zeni-su.com
auth0_custom_domain = "auth"
