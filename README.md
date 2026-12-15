# Days

"Days: Countdown & Count up", a minimal iOS app that counts days to or since a date, with home screen and lock screen widgets. For anyone tracking a trip, a launch, or a streak.

[On the App Store](https://apps.apple.com/app/id6816046229)

| Home | Detail | Widgets |
| --- | --- | --- |
| <img src="design/png/Home.png" width="220"> | <img src="design/png/Detail.png" width="220"> | <img src="design/png/WidgetsHome.png" width="220"> |

## What it shows

- Product defined spec first in [SPEC.md](SPEC.md), designs in `design/`.
- Native Swift and SwiftUI, with WidgetKit widgets and iCloud sync.
- Project generated from `project.yml` with XcodeGen, shipped with fastlane.

## Run

```
xcodegen generate
open Days.xcodeproj
```

Or from the command line, on a simulator:

```
xcodebuild -project Days.xcodeproj -scheme Days -destination 'platform=iOS Simulator,name=iPhone 17' build
```
