# ClipCast Recorder

`ClipCast Recorder` is an iOS app for recording screen sessions and creating face-cam reaction clips.

This repository is prepared as a portfolio-ready project with cleaned navigation and updated project naming.

## Highlights

- Screen recording flow based on ReplayKit broadcast extension
- Face-cam overlay and reaction composition pipeline
- Local recordings list with preview and sharing
- Onboarding + settings flow in SwiftUI
- Broadcast helper extension and setup UI extension

## Portfolio Adaptation

- Main app renamed from `ScreenRecorder` to `ClipCast`
- Main target/scheme/product renamed to `ClipCast`
- Paywall gating removed from onboarding, home, and settings
- RevenueCat runtime integration removed from app code
- RevenueCat package removed from resolved package lock

## Tech Stack

- Swift 5
- SwiftUI + UIKit interop
- ReplayKit
- AppsFlyer SDK
- iOS deployment target: 16.0+

## Project Structure

- `ClipCast/` - main iOS app source
- `ScreenRecoerderBroadcast/` - broadcast extension
- `ScreenRecoerderBroadcastSetupUI/` - setup extension UI
- `ClipCast.xcodeproj` - Xcode project

## Run In Xcode

1. Open `/Library/XCODEprojects/ARCHIVE/ScreenRecorder/ClipCast.xcodeproj`
2. Select scheme `ClipCast`
3. Build and run on iPhone Simulator (or device)

## Build From CLI

```bash
xcodebuild -project '/Library/XCODEprojects/ARCHIVE/ScreenRecorder/ClipCast.xcodeproj' \
  -scheme 'ClipCast' \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

## Notes

- App Group and bundle identifiers are currently kept from the original source project.
- Extension folder names keep original naming (`ScreenRecoerder...`) to avoid broad path churn.
- Xcode may show a warning that extension `CFBundleShortVersionString` differs from app version (`1.0` vs `1.0.3`). This does not block local debug build but should be aligned before release.
