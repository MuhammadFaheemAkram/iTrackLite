# Contributing to TrackLite

Thanks for your interest! TrackLite is a learning-focused, portfolio SDK, but contributions that improve clarity, correctness, or coverage are welcome.

## Getting started

1. Ensure you have **Xcode 16+** (developed on Xcode 26).
2. Clone the repo and open `TrackLite.xcodeproj`.
3. The SDK lives in `Packages/TrackLite/` (a local Swift Package); the sample app is the `SampleApp` target.

## Building & testing

```bash
# SDK package
cd Packages/TrackLite
swift build
swift test

# Sample app
xcodebuild build -project TrackLite.xcodeproj -scheme SampleApp \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

All changes must keep the package **building in Swift 6 language mode** and **all tests green**.

## Code style

- SwiftUI + Observation for UI; async/await + actors for concurrency.
- Keep the **public API minimal** — new SDK types are `internal` unless there's a clear reason to expose them.
- Preserve the layering: domain (`TrackLiteEvent`) / persistence (`EventEntity`) / wire (`EventDTO`) stay separate, bridged by `EventMapper`.
- Add brief comments to explain *why*, not to narrate obvious code.
- Every new Swift file uses the project header (`Created by BitFuse on DD/MM/YYYY.`).
- New behavior comes with Swift Testing coverage.

## Commits

This project uses [Conventional Commits](https://www.conventionalcommits.org/): `type(scope): message`, e.g. `feat(pipeline): add jitter to backoff`. Keep commits focused.

## Pull requests

- Describe the change and the motivation.
- Confirm the package builds, tests pass, and the sample app runs.
- Fill in the PR template checklist.

## Reporting bugs / requesting features

Use the issue templates under `.github/ISSUE_TEMPLATE/`.
