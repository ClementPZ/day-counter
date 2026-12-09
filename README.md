# Days (day-counter)

## What it is

"Days: Countdown & Count up", a minimal iOS app that counts days to or since
a date, with home screen and lock screen widgets. For anyone tracking a trip,
a launch, or a streak.

## Status

In progress, hackathon build.

## How to run it

```
xcodegen generate
open Days.xcodeproj
```

Or from the command line, on a simulator:

```
xcodebuild -project Days.xcodeproj -scheme Days -destination 'platform=iOS Simulator,name=iPhone 17' build
```

## Links

- Rules for the agent: [CLAUDE.md](CLAUDE.md)
- Where the work stands: [HANDOFF.md](HANDOFF.md)
- Product: [SPEC.md](Projects/day-counter/SPEC.md)
- Designs: `design/`

## Moved from HANDOFF, 9 Dec 2026

Detail as it stood when HANDOFF.md was shortened, kept word for word. The
current state and the next moves live in HANDOFF.md.

- Branch `main`, remote `origin` (github.com/ClementPZ/day-counter). Builds clean with zero warnings on iOS 26.5 simulator, verified on a real iPhone up to 1.0: widgets, lock screen, notifications.
- The license agreement was accepted on 6 Oct. The API kept answering REQUIRED_AGREEMENTS_MISSING_OR_EXPIRED for about 5 minutes afterwards, retry before concluding something is wrong.
- Listing 1.0 verified from App Store Connect: en-US and fr-FR text, 5 screenshots each (6.9 inch, the fifth is Notes), Free, 175 territories, age rating clean, App Privacy answered by hand "no data collected". Lanes `listing`, `pricing`, `attach`, `submit`, the `ship-ios-app` skill runs them.
- Portfolio pages live: https://clementpz.com/days (support and marketing URL) and /days/privacy. The landing links to the App Store since 7 Oct (commit 85b2f16 in portfoliomai2026, deploy confirmed).
- Header and Search Results assets on the version page are optional and need iOS 27 or later, left empty on purpose.
- `Days.xcodeproj` is generated and ignored by git. After any change to `project.yml` or a new file, run `xcodegen generate`.
- The App Group `group.com.clementpz.days` works on the simulator without a team, a device build needs it registered on the developer account, automatic signing does it once the team is set.
- iPhone only is set per target in `project.yml`. XcodeGen's app preset overrides a project level `TARGETED_DEVICE_FAMILY`, the build then targets iPad and Apple rejects the portrait only app.
- A simulator seed through `simctl spawn defaults write` never reaches the app group. Write `group.com.clementpz.days.plist` with a `counters.v1` data key straight into the group container's `Library/Preferences` (find it by `MCMMetadataIdentifier`), after a fresh install, app closed. Once the app has run, the simulator keeps the old data in memory and ignores the file: close the app, kill that simulator's own `cfprefsd` (child of this device's `launchd_sim`), write the plist, relaunch, and dedupe by title if a first write looked ignored. Since 9 Oct the simulator holds the check's test counters and one Days widget, its earlier data was replaced. The simulator typing tool drops letters when it types fast and mangles an apostrophe, retype rather than fight it.
- Simulator screenshots and taps lag the screen by about a second, retake before concluding a state. A tap in the 1.5 seconds after an alert or a menu closes is dropped. A swipe on a card only reveals its buttons, tap one. The widget gallery opens empty, search "Days". Confetti and animations are gone by then, grab them with `simctl io screenshot` right after launch.
- `CelebrationView` dismisses by id, never `removeFirst`: two quick taps emptied the queue twice and crashed.
- App Store Connect is signed in on Clement's Chrome only. Reach it with the Claude in Chrome extension (Chrome running, side panel signed in), the built-in browser pane is not signed in and I may not type his Apple password. The extension store link opens in Safari when it is the default browser, paste it into Chrome.
- A `List` row with a `NavigationLink` shows a chevron, Home uses a `Button` that appends to the path instead.
- A `TextField` in an `HStack` sizes to its content, not the row, unless given `.frame(maxWidth: .infinity)`, otherwise half the row ignores taps.
- The navigation bar is hidden for the custom header, `App/SwipeBack.swift` restores the swipe back gesture.
- `xcodebuild` never writes new keys into the `.xcstrings`, only the Xcode app does. A new string needs Xcode open once, or the key added by hand, with `%@` for a String and `%lld` for an Int.
- A catalog plural variation must contain the number, so `DayMath.unit` keeps "%lld Jour" in the catalog and cuts the number off in code.
- French runs longer than English: "Modifier le compteur" truncated in the sheet header, so its French is "Modifier". Check the header and the toggles on any new French string.
- The API key is named "Claude Admin", Admin role, Key ID in the file name `~/.appstoreconnect/private_keys/AuthKey_<id>.p8` and under Users and Access, Integrations, App Store Connect API, where the Issuer ID also sits. Session shell access to that folder was denied once, Claude in Chrome can read the two IDs from the page.
- Without the API key, a build still ships: `xcodebuild archive` then `xcodebuild -exportArchive` with an ExportOptions plist, `method app-store-connect`, `destination upload`, `-allowProvisioningUpdates`, uses the account signed in to Xcode (done for 1.2).
- Xcode's signed in account can expire ("Failed to Use Accounts", 17 Oct). Export with the API key instead: `-authenticationKeyPath/ID/IssuerID` on `xcodebuild -exportArchive`, destination export, then `altool` validate and upload. The Key ID and Issuer are in [[Projects/SpotA/TESTFLIGHT|TESTFLIGHT]], same Admin key. zsh does not split a flags variable, write them inline.
- `altool` cannot find the app by bundle ID with this key, pass `--apple-id 6816046229 --bundle-id com.clementpz.days --bundle-version <build> --bundle-short-version-string <version>` to validate and upload.
- The `attach` lane takes only a build whose pre release version equals `MARKETING_VERSION`. Before that fix it took the newest build in the list, which was build 4 of 1.0 while build 5 was still processing, and Apple refused it. Processing takes about 12 minutes.
