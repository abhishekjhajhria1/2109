# ADR-0119: The app's permanent identity - `com.saekhi.app`

- **Status:** Accepted - 13 Nov 2026, **changeable until the first Play
  upload**, and after that never. Built: Android's application id, the iOS
  bundle id and the iOS App Group. The release build compiles and installs
  under the new id; **not yet driven on a device** (the share target, the
  tiles, the shortcuts and the widgets resolving under it is the M07 device
  item).
- **Date:** 2026-11-13 (the number was reserved by the plan's M05 on
  19 Oct 2026).
- **Deciders:** Claude, by default, on the owner's instruction. `q-app-id`
  was open with `com.saekhi.app` recommended (28-29 Oct: the name is Saekhi
  and the owner holds saekhi.com). On 12 Nov the owner said *"Just make
  everything work and make sure we can list this app on playstore"*, and the
  template id under a TODO was the one thing that would have made the first
  upload permanent under the wrong name. **The owner can still say another
  id**: it is one line until a build is uploaded.
- **No schema change.** The op log carries no package name.

## Context

Play knows an app by its application id, and the first upload fixes it for
ever: a different id is a different app with no users and no reviews. Ours
was still `com.constellation.constellation`, Flutter's template under its
TODO, from before the product had a name. The App Store does the same with
the bundle id, and an iOS App Group (how the app, its widget and its share
extension share files) is named once and registered on the developer account.

## Decision

1. **Android `applicationId = "com.saekhi.app"`**, the reverse of saekhi.com.
   `res/xml/shortcuts.xml`'s `targetPackage` follows it.
2. **iOS `PRODUCT_BUNDLE_IDENTIFIER = com.saekhi.app`** (and
   `com.saekhi.app.RunnerTests`), and **the App Group is
   `group.com.saekhi.app`** in all its places: the three entitlements files,
   `GlanceStore.group`, `GlanceWidget`'s `group`, `Shot.inbox`,
   `Opening`'s suite, `KeepViewController.group`, and both privacy manifests'
   notes. `run-on-ios.md` names it.
3. **What does not change, deliberately:**
   - **The Kotlin `namespace` and package stay `com.constellation.constellation`.**
     The plan said to move them together. They are where the code lives and
     what `R` is generated under; nobody outside the app sees them, Play does
     not read them, and moving twenty-five files would change nothing a
     reader or a store can tell. A component is named
     `com.saekhi.app/com.constellation.constellation.MainActivity`, which
     Android allows and many apps ship.
   - **Intent actions and activity types** (`com.constellation.constellation.SAY`,
     the share category `...category.KEEP`, iOS's `NSUserActivityTypes`, the
     Focus condition) are names inside the app, not the id; renaming them would
     break pinned shortcuts for no gain.
   - **The iOS Keychain service name** stays: renaming it is the one change
     here that would orphan something, and it identifies nothing outside.
   - **The sealing labels** `11x/party/v1` and `11x/lend/v1` (DECISIONS.md)
     never change; they are not derived from the id.

## Options considered

| Option | Why not |
|---|---|
| Keep `com.constellation.constellation` | It names a product that does not exist, under a template TODO, for ever |
| `in.saekhi.app` | The owner holds saekhi.com, not saekhi.in; a reverse domain should be one the owner controls |
| Move the Kotlin package too (the plan's M05) | Twenty-five files and every manifest name moved for nothing visible; the id is what is permanent, the namespace can move any day |
| Wait for the owner to choose | They asked for the app to be listable; the id was the blocker, and it stays changeable until they upload |

## Consequences

- **An APK built before this installs beside the new one**, as a second app
  with nothing in it. Move what you have with *Settings > Backup* (save in
  the old, restore in the new), then remove the old app. No reader exists
  yet, so no migration is written.
- `adb` commands in the runbooks name `com.saekhi.app`.
- On the App Store, the bundle id and the App Group must be registered on the
  owner's developer account before the Glance and Keep targets are made.

## Revisit when

- Never after the first upload. Before it, if the owner names another id.
