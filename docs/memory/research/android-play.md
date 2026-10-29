# What Nogging can read on Android to model a person's habits and health: permissions, Play requirements and risks (as of 20 Oct 2026)

Research only. Nothing in the repo was edited, committed or pushed. Sources were fetched today from developer.android.com, support.google.com, source.android.com and developers.google.com, and a few from AOSP and the press. Anything marked **UNCONFIRMED** I could not verify against an official page.

## 0. The two screenshots, and what the repo already does

**Screenshot 1, the You screen.** It shows a grey network "sky" behind the serif title "You", a gear button sitting inside the sky at the top right, and a tick ruler reading "237 UNLIT · ONE TICK = 2". Below that: "0 of 237 held", a privacy line, NOTES, "Write a note", "A topic of your own", and a microphone button.

**Screenshot 2, the dialog.** Android's "App was denied access" dialog on the **App usage data** screen for Nogging 0.2.0. It says "this restricted permission", links to "Learn how to allow access", and has one Close button. This is the Restricted Settings / Enhanced Confirmation block, which applies to apps installed from a downloaded or local file (§1.4).

**What the repo already has** (read, not changed):
- `app/android/app/src/main/kotlin/com/constellation/constellation/ScreenTime.kt` already uses `PACKAGE_USAGE_STATS`. It reads only the screen-on / screen-off events and returns **one total**. It skips per-app events "without looking at it", stores nothing, and is gated by both the system grant and the `WatchingAllowed` op (ADR-0103 §4). **The owner's dialog was this permission being blocked.**
- `Rest.kt` together with `<uses-permission android.permission.health.READ_SLEEP>` in the manifest is the Health Connect sleep reader.
- `docs/adr/0073-health-data-is-an-argument-and-never-an-op.md` says health data reaches the core as an argument and is **never an op**; only the consent is an op. Sleep may never touch the FSRS schedule. One comparison is allowed, about recall.
- `docs/adr/0099-…drift…` already rules out "no streaks, no totals, no scores".
- `minSdk = 33` (Android 13), from `app/android/app/build.gradle*`.

---

## 1. Usage access (`PACKAGE_USAGE_STATS` / `UsageStatsManager`)

### 1.1 What can be read

| API | What it returns | Since | Source |
|---|---|---|---|
| `queryUsageStats(interval, begin, end)` | Per-package `UsageStats` (foreground time, last used) in daily, weekly, monthly or yearly buckets. "The begin and end times… may be expanded to the nearest whole interval." | API 21 | [UsageStatsManager](https://developer.android.com/reference/android/app/usage/UsageStatsManager) |
| `queryEvents(begin, end)` | A raw event stream. "Events are only kept by the system for a few days." | API 21 | same |
| `queryEvents(UsageEventsQuery)` | The event stream, filtered | API 35 | same |
| `queryEventStats(...)` | Aggregated counts and durations for exactly four events: `SCREEN_INTERACTIVE`, `SCREEN_NON_INTERACTIVE`, `KEYGUARD_SHOWN`, `KEYGUARD_HIDDEN` | API 28 | same |
| `queryAndAggregateUsageStats` | A map keyed by package name | API 21 | same |
| `queryEventsForSelf`, `getAppStandbyBucket` | Only the calling app's own data. **These need no permission.** | API 28 | same |

- **Event types** ([UsageEvents.Event](https://developer.android.com/reference/android/app/usage/UsageEvents.Event)):
  - `ACTIVITY_RESUMED` / `PAUSED` / `STOPPED` (29)
  - `SCREEN_INTERACTIVE` / `NON_INTERACTIVE` (28)
  - `KEYGUARD_SHOWN` / `KEYGUARD_HIDDEN` (28). `KEYGUARD_HIDDEN` "typically happens when the user unlocks their phone after turning it on", so **unlock count is the number of `KEYGUARD_HIDDEN` events**.
  - `USER_INTERACTION` (23)
  - `DEVICE_STARTUP` / `SHUTDOWN` (29)
  - `FOREGROUND_SERVICE_START` / `STOP` (29)
  - `STANDBY_BUCKET_CHANGED` (28)
  - `SHORTCUT_INVOCATION` (25)
- **Locked phone:** from Android R, all of these "return null" while the user is not unlocked (same page).
- **New in "version 37.2":**
  - `queryAppUsageDuration(AppUsageDurationQuery)` gives per-app totals in calendar-aligned buckets ("midnight to midnight local time"), "only… the past 30 days" ([AppUsageDurationQuery](https://developer.android.com/reference/android/app/usage/AppUsageDurationQuery)).
  - It needs `QUERY_APP_USAGE`, whose protection level is **`internal|role`** ([Manifest.permission](https://developer.android.com/reference/android/Manifest.permission)), so a normal app cannot hold it.
  - I could not find it in AOSP `main` `roles.xml` ([AOSP roles.xml](https://android.googlesource.com/platform/packages/modules/Permission/+/refs/heads/main/PermissionController/res/xml/roles.xml)). **UNCONFIRMED** which role grants it, and whether Nogging's assistant role (ADR-0114) would. Do not plan on it.
- **App categories:** `ApplicationInfo.category` has GAME, AUDIO, VIDEO, IMAGE, SOCIAL, NEWS, MAPS, PRODUCTIVITY, ACCESSIBILITY and UNDEFINED ([ApplicationInfo](https://developer.android.com/reference/android/content/pm/ApplicationInfo)).
  - It is set by each developer, and many apps leave it UNDEFINED. **UNCONFIRMED** how much coverage that leaves.
  - Reading another app's `ApplicationInfo` needs package visibility. Usage access is **not** among the cases that are visible automatically ([package visibility](https://developer.android.com/training/package-visibility/automatic)).
  - Broad visibility (`QUERY_ALL_PACKAGES`, or "alternative methods to approximate" it) needs a declaration and is limited to core use ([Play sensitive permissions](https://support.google.com/googleplay/android-developer/answer/16585319)).
  - Whether a `<queries>` entry for launcher intents counts as approximating broad visibility is **UNCONFIRMED**. Risk: medium.

### 1.2 Digital Wellbeing has no public data API
- Nothing on developer.android.com documents a Digital Wellbeing data API.
- The only public "wellbeing" hook is Android 15's `ZenDeviceEffects` / `AutomaticZenRule` (grayscale, dimmed wallpaper, night mode). That is an **output**, not data ([Android 15 features](https://developer.android.com/about/versions/15/features); press coverage: [SamMobile](https://www.sammobile.com/news/android-15-digital-wellbeing-third-party-app-integration/), [Android Police](https://www.androidpolice.com/android-15-could-open-up-digital-wellbeing-features-to-third-party-apps/)).
- Third-party screen-time apps read the same `UsageStatsManager` data that Digital Wellbeing reads.
- **Confirmed as far as public docs go:** "use data from Digital Wellbeing" means `UsageStatsManager`.

### 1.3 Play policy and declarations
- **No declaration form.** The Play page that lists every permission needing a declaration covers photos/video, SMS/Call Log, background location, All files access, `QUERY_ALL_PACKAGES`, Accessibility, `REQUEST_INSTALL_PACKAGES`, Health Connect, `USE_EXACT_ALARM` and `USE_FULL_SCREEN_INTENT`. It does not mention usage access at all ([16585319](https://support.google.com/googleplay/android-developer/answer/16585319)). That is silence, not a stated exemption. Check Play Console when uploading (**UNCONFIRMED**).
- **The User Data policy still applies.** It names "inventory of other apps on the device… and other sensitive device or usage data" ([User Data](https://support.google.com/googleplay/android-developer/answer/10144311)). Where access "may not be within the reasonable expectation of the user", Play requires:
  - an in-app disclosure, "displayed in the normal usage of the app and not require the user to navigate into a menu or settings";
  - the disclosure must "describe the data", "explain how the data will be used", and "immediately precede" the request;
  - consent by "affirmative user action"; tapping away is not consent.
  - Suggested format: "[This app] collects/transmits/syncs/stores [type of data] to enable [feature], [in what scenario]."
  - Users must be directed to system settings for special permissions ([16585319](https://support.google.com/googleplay/android-developer/answer/16585319)).
- **Data safety:** "User data accessed by your app that is only processed locally on the user's device and not sent off device does not need to be disclosed" ([Data safety](https://support.google.com/googleplay/android-developer/answer/10787469)). On-device-only usage data is not declared there; the privacy policy must still describe it.
- **Rejection risk:**
  - Low for a screen-on total or unlock count with a proper disclosure.
  - Medium for per-app or per-category time, because that is app inventory and invites a `QUERY_ALL_PACKAGES` question.

### 1.4 Restricted settings (the owner's dialog)

**Which Android versions.**
- **Android 13** introduced "restricted settings" for sideloaded apps. It covered Accessibility and Notification listener (secondary sources: [9to5Google 2022](https://9to5google.com/2022/05/06/android-13-sideloaded-accessibility/)). Google's help page gives no version table ([Android Help](https://support.google.com/android/answer/12623953)).
- **Android 15 CDD §9.8 (repeated word for word in the Android 16 CDD)** requires the block for:
  - **Usage access (`OPSTR_GET_USAGE_STATS`)**
  - Accessibility
  - Notification listener
  - Device admin
  - Display over other apps
  - the Dialer and SMS roles
  - the SMS runtime group
- Devices "MUST enable Restricted Settings as the default" and "MUST only allow user confirmation… from the Covered Application's AppInfo page" ([Android 15 CDD](https://source.android.com/docs/compatibility/15/android-15-cdd), [Android 16 CDD](https://source.android.com/docs/compatibility/16/android-16-cdd)).
- The CDD also *strongly recommends* covering more: exact alarms, All files, Install unknown, Modify system settings, PiP, Turn screen on, Full-screen intent, Wi-Fi control, and **Do not disturb (`MANAGE_NOTIFICATIONS`)**. So DND access may also be blocked on some phones.
- Since usage access was blocked, **the owner's phone is almost certainly Android 15 or newer.**

**Why it hits only sideloaded apps.**
- "Covered Applications" are those installed as `PACKAGE_SOURCE_DOWNLOADED_FILE` ("downloaded… through an application (for example, a messaging application or a browser) other than an 'app store'") or `PACKAGE_SOURCE_LOCAL_FILE` ("the application was sideloaded") ([CDD](https://source.android.com/docs/compatibility/15/android-15-cdd), [PackageInstaller](https://developer.android.com/reference/android/content/pm/PackageInstaller)).
- **A Play install (including internal, closed and open testing tracks) is `PACKAGE_SOURCE_STORE` and is not covered.**
- I believe an `adb install` is not covered either, which would explain why the emulator never showed this. **UNCONFIRMED**: the CDD names only the two sources above.

**What the user does** ([Android Help](https://support.google.com/android/answer/12623953)):
1. Open Settings, then Apps, then Nogging (or "See all apps", then Nogging).
2. Tap the ⋮ (More) menu, then **Allow restricted settings**.
3. Follow the on-screen confirmation (PIN or biometric).
4. Go back to Settings, then Usage access / App usage data, then Nogging, and turn it on.

Google warns: "We don't recommend that you allow restricted settings unless you trust the app developer." Two details are **UNCONFIRMED** from official sources (they come from secondary guides): that the ⋮ item may appear only after one denied attempt, and that the Android 15+ wording is the "App was denied access" dialog.

**Related, for sideloading generally.** Android developer verification starts 30 Sep 2026 in Brazil, Indonesia, Singapore and Thailand, and goes global in 2027. There are "limited distribution accounts" for up to 20 devices, and an "advanced flow" for power users ([developer verification](https://developer.android.com/developer-verification)). India is not in the first wave.

---

## 2. Health Connect

### 2.1 Platform availability
- "Starting Android 14 (API Level 34), Health Connect is part of the Android Framework." On Android 13 and lower, "you need to install the Health Connect app from the Google Play Store" ([get started](https://developer.android.com/health-and-fitness/guides/health-connect/develop/get-started)).
- The SDK supports API 26+, and the Health Connect app needs API 28+.
- **With Nogging's minSdk 33, Android 13 users must install the Health Connect app.**
- An app must declare a privacy-policy rationale activity for both `androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE` (≤13) and an alias for `VIEW_PERMISSION_USAGE` + `HEALTH_PERMISSIONS` (14+). The repo manifest already has the `START_VIEW_PERMISSION_USAGE` alias (manifest line ~197).

### 2.2 Read data types
All are `android.permission.health.READ_*` ([data types](https://developer.android.com/health-and-fitness/guides/health-connect/plan/data-types)).

| Want | Record | Permission | Notes |
|---|---|---|---|
| Sleep (with stages) | `SleepSessionRecord` | `READ_SLEEP` | already in the manifest |
| Steps | `StepsRecord`, `StepsCadenceRecord` | `READ_STEPS` | On-device step counting uses `TYPE_STEP_COUNTER`, is "active only when at least one application… has been granted READ_STEPS", and from June 2026 is attributed to a device-specific SPN, not `"android"` ([read data](https://developer.android.com/health-and-fitness/guides/health-connect/develop/read-data)) |
| Exercise | `ExerciseSessionRecord` | `READ_EXERCISE` (+ `READ_EXERCISE_ROUTE` for routes) | |
| Heart rate | `HeartRateRecord` | `READ_HEART_RATE` | |
| Resting HR | `RestingHeartRateRecord` | `READ_RESTING_HEART_RATE` | |
| HRV | `HeartRateVariabilityRmssdRecord` | `READ_HEART_RATE_VARIABILITY` | |
| Mindfulness | `MindfulnessSessionRecord` | `READ_MINDFULNESS` | feature flag `FEATURE_MINDFULNESS_SESSION` |
| Activity intensity | `ActivityIntensityRecord` | `READ_ACTIVITY_INTENSITY` | `FEATURE_ACTIVITY_INTENSITY` |
| Hydration / Nutrition | `HydrationRecord` / `NutritionRecord` | `READ_HYDRATION` / `READ_NUTRITION` | |
| Weight / height / body fat | `WeightRecord` … | `READ_WEIGHT`, `READ_HEIGHT`, `READ_BODY_FAT` … | |
| Cycle | `MenstruationPeriodRecord`, `OvulationTestRecord`, `CervicalMucusRecord`, `BasalBodyTemperatureRecord`, `IntermenstrualBleedingRecord`, `SexualActivityRecord` | `READ_MENSTRUATION` etc. | |
| Vitals | blood pressure, glucose, SpO2, respiratory rate, body/skin temperature | `READ_BLOOD_PRESSURE` etc. | skin temperature is `FEATURE_SKIN_TEMPERATURE` |
| Calories, distance, floors, elevation, power, speed, wheelchair pushes, planned exercise | … | … | `PLANNED_EXERCISE` is behind a feature flag |

- Play's FAQ also lists **new** `READ_ALCOHOL_CONSUMPTION`, `READ_MENSTRUAL_CYCLE_PHASE` and granular `READ_SYMPTOM_*` permissions ("no ALL_SYMPTOMS"). These are "subject to heightened scrutiny" ([Play HC FAQ](https://support.google.com/googleplay/android-developer/answer/12991134)). They were not yet in the developer data-type table, so their availability is **UNCONFIRMED**.
- **Background reads:** `android.permission.health.READ_HEALTH_DATA_IN_BACKGROUND`, checked with `FEATURE_READ_HEALTH_DATA_IN_BACKGROUND` ([read data](https://developer.android.com/health-and-fitness/guides/health-connect/develop/read-data)).
- **History:** "By default, all applications can read data… for up to 30 days prior to when any permission was first granted." Older data needs `READ_HEALTH_DATA_HISTORY`; without it, reading older records "results in an error". Uninstalling the app resets the window.
- **Android 16:** `BODY_SENSORS` is replaced by granular `android.permissions.health.*` permissions, and mobile apps "must also declare an activity to display the app's privacy policy" ([Android 16 behavior changes](https://developer.android.com/about/versions/16/behavior-changes-16)).

### 2.3 Play requirements
- **Approved use cases only:** "fitness and wellness, rewards, fitness coaching, corporate wellness, medical care, health research, and games". Also: "Only applications or services with one or more features designed to benefit users' health and fitness are permitted" ([16585319](https://support.google.com/googleplay/android-developer/answer/16585319)).
  - The "Fitness, wellness and coaching" list includes "analyzing sleep health and patterns" and "offering guided exercises or meditation sessions" ([FAQ](https://support.google.com/googleplay/android-developer/answer/12991134)).
- **Declaration:** in Play Console, App content, **Health apps** form. Select features, then "explain how the app uses each Health Connect data type". Access is "allow-listed for a package name regardless of app version" ([declare access](https://developer.android.com/health-and-fitness/guides/health-connect/publish/declare-access)).
  - "Needed for app functionality" is cited as an *incomplete* justification.
  - Common reasons for denial: "Misalignment with approved use cases", and "Requesting a bulk list of permissions".
  - **No video** is mentioned for Health Connect (unlike background location).
- **Undeclared access:** users get an error dialog when linking.
- **Health apps policy:** all developers complete the Health apps declaration. A privacy policy is required in Play Console and in the app, at a "publicly accessible and non-geofenced URL (no PDFs)". "If your app is not primarily a health app, but has health-related features… it is still in scope… It should be clear to the user the connection between the app's core functionality and the collection of health related data" ([Health Content and Services](https://support.google.com/googleplay/android-developer/answer/16679511)).
- **Privacy policy contents:** what data, use and sharing, retention and deletion, security practices. The policy on the Play listing must be the same one shown from Health Connect's privacy-policy link.
- **Limited Use:** no ads, no data brokers, no credit or insurance uses. No "headless" apps. No apps that "solely target children".
- **Risk for Nogging:**
  - **Medium for `READ_SLEEP` alone**, if presented as a user-facing sleep-and-recall insight (ADR-0073 §2). That is "analyzing sleep… patterns", tied to a visible feature.
  - **High** for a broad bundle (HR, HRV, cycle, nutrition) in a study app. That is "Misalignment" plus "bulk list".
  - The repo plan already proposes a by-flag fallback (docs/plans/2026-10-19-the-plan.md:899). Keep it.

---

## 3. Activity recognition, Sleep API, step counter

- **`ACTIVITY_RECOGNITION`:** dangerous runtime permission, API 29 ([Manifest.permission](https://developer.android.com/reference/android/Manifest.permission)). It is required "for apps that need to detect the user's step count or classify the user's physical activity" ([Android 10 privacy changes](https://developer.android.com/about/versions/10/privacy/changes)). That covers the raw `TYPE_STEP_COUNTER` / `TYPE_STEP_DETECTOR` sensors.
- **Transition API** (Play services `play-services-location`):
  - activities `IN_VEHICLE`, `ON_BICYCLE`, `RUNNING`, `STILL`, `WALKING`, with ENTER and EXIT transitions;
  - delivered to a `PendingIntent`;
  - manifest permission `com.google.android.gms.permission.ACTIVITY_RECOGNITION` (plus the runtime permission on 29+) ([transitions](https://developer.android.com/develop/sensors-and-location/location/transitions)).
- **Sleep API:** `ActivityRecognitionClient.requestSleepSegmentUpdates()` is still documented ([reference](https://developers.google.com/android/reference/com/google/android/gms/location/ActivityRecognitionClient)).
  - It gives one `SleepSegmentEvent` per day "after a high-confidence awakening", plus optional `SleepClassifyEvent` "every 10 minutes" with a confidence value.
  - Re-register after `BOOT_COMPLETED` / `MY_PACKAGE_REPLACED`. Not on watches.
  - Power saving reduces its quality.
  - The **codelab is marked "deprecated and will be removed soon"** ([codelab](https://developer.android.com/codelabs/android-sleep-api)). Whether the API itself is being deprecated is **UNCONFIRMED**; the reference page does not mark it so. Prefer Health Connect `READ_SLEEP`.
- **Recording API on mobile** (replaces the Google Fit Android API):
  - step, distance and calories deltas;
  - no Google account needed, data stays on the device;
  - "data since the latest subscription – for up to 10 days" ([Recording API](https://developer.android.com/health-and-fitness/guides/recording-api)).
  - Google recommends it for users on Android 13 and lower.
- **Play:** no declaration form for `ACTIVITY_RECOGNITION` (not listed in [16585319](https://support.google.com/googleplay/android-developer/answer/16585319)). But Play's health FAQ says standard permissions "used… to collect or infer sensitive health information" fall under the same health principles ([FAQ](https://support.google.com/googleplay/android-developer/answer/12991134)), and they may bring the app into the Health apps declaration. Risk: low to medium.
- **What users see:** the "Physical activity" runtime prompt.

---

## 4. Calendar, notification listener, accessibility, location

### Calendar (`READ_CALENDAR`)
- Dangerous runtime permission, API 1 ([Manifest.permission](https://developer.android.com/reference/android/Manifest.permission)).
- Gives `CalendarContract.Events`, `Instances` (recurrences expanded) and `Attendees` ([Calendar provider](https://developer.android.com/identity/providers/calendar-provider)).
- Play: no declaration. Play's own example is "Request dangerous permissions (for example, READ_CALENDAR) with a runtime request and a clear explanation" ([16585319](https://support.google.com/googleplay/android-developer/answer/16585319)). The User Data disclosure rules apply.
- The docs note that apps which only insert events can use intents with no permission. Nogging already does this (ADR-0111).
- Risk: low.

### Notification listener (`NotificationListenerService`)
- Bound with `BIND_NOTIFICATION_LISTENER_SERVICE`. The user grants it on a dedicated special-access screen ([NotificationListenerService](https://developer.android.com/reference/android/service/notification/NotificationListenerService)).
- **It is a Restricted Setting for sideloaded apps** (CDD §9.8, above).
- Android 15 stops "untrusted apps that implement a NotificationListenerService from reading unredacted content from notifications where an OTP has been detected" ([Android 15 changes, all apps](https://developer.android.com/about/versions/15/behavior-changes-all)).
- Play: **no declaration form found** in [16585319](https://support.google.com/googleplay/android-developer/answer/16585319) (silence). The User Data policy applies in full, since every notification from every app is read.
- Risk: medium to high. Reviewers judge "reasonable expectation" (**UNCONFIRMED** how strictly in practice).

### Accessibility (`AccessibilityService`)
- `isAccessibilityTool=true` is only for apps "designed to help people with disabilities". Every other app needs an **accessibility declaration in Play Console**, a demo video, in-app disclosure plus consent, and a mention in the store listing ([16585319](https://support.google.com/googleplay/android-developer/answer/16585319)).
- **Play explicitly says the API "is not designed and cannot be requested for… an app that autonomously initiates, plans, and executes actions or decisions."** That rules out a Jarvis that drives other apps.
- Also a Restricted Setting when sideloaded.
- Risk: **very high. Do not use it.**

### Location and geofencing ("at the library")
- Geofences need `ACCESS_FINE_LOCATION` **and** `ACCESS_BACKGROUND_LOCATION` (Android 10+). The limit is 100 per app per user; a 100 m minimum radius is recommended ([geofencing](https://developer.android.com/develop/sensors-and-location/location/geofencing)).
- `ACCESS_BACKGROUND_LOCATION` is a "hard restricted permission" ([Manifest.permission](https://developer.android.com/reference/android/Manifest.permission)).
- Play requires a **Permissions Declaration Form plus a video of about 30 seconds** showing the feature, the prominent disclosure and the runtime prompt. Only **one** background-location feature may be declared, and it must be "core functionality… without which your app is broken" ([background location](https://support.google.com/googleplay/android-developer/answer/9799150)).
- A study planner's "you're at the library" is not core. Risk: **high**.
- Alternative: foreground-only location while the app is open, or let the reader say "I'm at the library" themselves. The second fits rule 4 better.

---

## 5. Focus, Do Not Disturb, Modes

- **Access:** the user grants Notification policy access through `Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS`. The manifest marker `ACCESS_NOTIFICATION_POLICY` is a normal permission. `addAutomaticZenRule` "Throws a SecurityException if policy access is not granted" ([NotificationManager](https://developer.android.com/reference/android/app/NotificationManager)).
- **Android 15+:** apps targeting 35+ "can no longer change the global state or policy of DND… apps must contribute an AutomaticZenRule". Calls to `setInterruptionFilter` create an implicit rule ([Android 15 changes for apps targeting 15](https://developer.android.com/about/versions/15/behavior-changes-15)).
- **Rule options** (Android 15 features):
  - a `type`: `TYPE_SCHEDULE_TIME`, `SCHEDULE_CALENDAR`, `BEDTIME`, `DRIVING`, `IMMERSIVE`, `THEATER`, `TRANSIT`, `OTHER`, `MANAGED` ([AutomaticZenRule](https://developer.android.com/reference/android/app/AutomaticZenRule));
  - an icon and a `triggerDescription`;
  - `ZenDeviceEffects`: grayscale, dimmed wallpaper, ambient display suppressed, night mode ([ZenDeviceEffects](https://developer.android.com/reference/android/service/notification/ZenDeviceEffects)).
- `areAutomaticZenRulesUserManaged()` (API 35): when true, apps "should defer rule management to system settings".
- **What an app may honestly do:** create a "Study" mode (type OTHER or SCHEDULE_TIME) that the reader turns on. It shows in the system's Modes, can turn the screen grayscale, and the user can edit or override it.
- **Sideloaded:** "Do not disturb (`MANAGE_NOTIFICATIONS`)" is on the CDD's strongly-recommended Restricted Settings list, so it may be blocked like usage access on some phones.
- **Play:** no declaration found. Risk: low.

---

## 6. On-device AI (Gemini Nano, AICore, ML Kit GenAI)

- **Gemini Nano runs inside AICore,** a system service. AICore "doesn't store any record of the input data or the resulting outputs" and has no direct internet access ([Gemini Nano](https://developer.android.com/ai/gemini-nano)).
- **ML Kit GenAI APIs:** Prompt, Summarization, Proofreading, Rewriting, Image Description, Speech Recognition ([ML Kit GenAI](https://developers.google.com/ml-kit/genai)).
- **Which phones:**
  - Summarization, Proofreading, Rewriting and Image Description run on about 60 named flagships: Pixel 9/10/11, Galaxy S25/S26/Fold7/Fold8/Flip8, OnePlus 13/15, Xiaomi 15/17, vivo X200/X300, OPPO Find X8/X9 and others.
  - The Prompt API runs on a narrower list (nano-v2 / v3 / v4).
  - **A mid-range phone typical of a CAT or GRE student will mostly not have it.** Always call `checkFeatureStatus()`.
- **Limits:**
  - "inference is permitted only when the app is the top foreground application", including no foreground services (`BACKGROUND_USE_BLOCKED`);
  - per-app quotas (`BUSY`, `PER_APP_BATTERY_USE_QUOTA_EXCEEDED`);
  - Summarization input "under 4000 tokens", articles over 400 characters, English, Japanese and Korean only;
  - "not supported on devices with an unlocked bootloader" ([summarization](https://developers.google.com/ml-kit/genai/summarization/android)).
- **Play:** "Apps that generate content using AI must contain in-app user reporting or flagging features" ([AI-generated content](https://support.google.com/googleplay/android-developer/answer/13985936)). The page does not say whether on-device models are exempt (**UNCONFIRMED**). Assume they are not.
- **Rule 3:** a summary is a surface rendering of text, not a decision. The core must still decide what to surface.

---

## 7. Where the owner's wish meets the repo's rules

| Owner's ask | Rule it meets | Options |
|---|---|---|
| "use data from Digital Wellbeing" | No such API (§1.2). Usage access is what exists. | (a) Keep `ScreenTime.kt` total-only (built, low risk). (b) Add the unlock count from `KEYGUARD_HIDDEN` (same grant, same disclosure). (c) Per-app or category time: a new consent op (ADR-0057 forbids widening `WatchingAllowed`), app-inventory sensitivity, and possibly a package-visibility question. |
| "trace user's habits, health and all other stuff" | **Rule 4**: one consent op per signal, off by default. **ADR-0073**: a health signal is an argument and never an op, and may not touch FSRS. **Taste**: no streaks, scores, totals or rankings of a person. | Each signal gets its own explicit "yes", is read on demand, and is passed to the core as an argument, not logged. The core may say *a sentence about recall* (ADR-0073 §2). It may not show "screen-time score", "health score" or "habit streak". Storing habit history as ops would make it permanent and synced; that needs its own ADR and goes against ADR-0073's reasoning. |
| "rust brain will decide how to help" | **Rule 3**, which fits. | The Kotlin side reads and hands over numbers (as `ScreenTime.kt` and `Rest.kt` do). `brain_day` and `Session::rested` decide. |
| "assistant like Alfred / Jarvis" | Play bans Accessibility for "an app that autonomously initiates, plans, and executes actions or decisions". The ADR-0108/0109 model is "each power asked for". | Proposes, never acts: intents, the assistant role (ADR-0114), a Study mode via `AutomaticZenRule`, calendar via intents, notifications. Every action a tap. |
| "at the library" style context | Background location: one core feature, a video, high risk. | Foreground-only location, or the reader says "I'm studying now". The second also feeds Study mode. |
| "suggest topics based on this tracking" | ADR-0073 §3 says the schedule may not be conditioned on a signal one device can read and another cannot (I-24). | Signals may shape *when* or *how much* (Today's load), never FSRS intervals, unless a measured ADR says otherwise. |

**Distribution, most important.** Ship through a Play closed or internal testing track rather than APK files. That removes Restricted Settings entirely (Play installs are `PACKAGE_SOURCE_STORE`). Until then, each tester needs the "Allow restricted settings" steps in §1.4 before granting usage access (and DND access or a notification listener, if those are ever added).

## Risk summary

| Signal | Permission | Play form | Video | Sideload blocked | Rejection risk |
|---|---|---|---|---|---|
| Screen-on total, unlocks | `PACKAGE_USAGE_STATS` (special) | none found | no | **yes (A15+)** | low |
| Per-app / category time | same + package visibility | possibly `QUERY_ALL_PACKAGES` | maybe | yes | medium |
| Sleep | HC `READ_SLEEP` | Health apps declaration | no | no | medium |
| Steps, exercise, HR, HRV, mindfulness | HC `READ_*` | Health apps declaration, per type | no | no | medium to high (scope) |
| Cycle, alcohol, vitals, symptoms | HC `READ_*` | heightened scrutiny | no | no | high |
| HC background / >30 days | `READ_HEALTH_DATA_IN_BACKGROUND` / `_HISTORY` | Health apps declaration | no | no | medium |
| Walking / still / vehicle | `ACTIVITY_RECOGNITION` | none | no | no | low to medium |
| Calendar read | `READ_CALENDAR` | none | no | no | low |
| Notifications | notification listener | none found | no | **yes** | medium to high |
| Accessibility | `AccessibilityService` | **declaration** | **yes** | **yes** | very high (barred for autonomous agents) |
| Library geofence | fine + background location | **declaration** | **yes, ~30 s** | no | high |
| Study mode | DND policy access + `AutomaticZenRule` | none | no | possibly | low |
| On-device summaries | none (ML Kit GenAI) | AI-content reporting | no | no | low (few devices) |