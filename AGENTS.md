# AGENTS.md

Rules for coding agents (T3 Code and others) working in this repo.

## Before you open a PR

Run these on the Mac and open the PR only if every required check passes.

```bash
xcodegen generate
pod install
SIM=$(xcrun simctl list devices available | grep -m1 -oE 'iPhone [^(]+' | sed 's/ *$//')   # first available iPhone simulator
DEST="platform=iOS Simulator,name=$SIM"
xcodebuild -workspace BeautyCamMVP.xcworkspace -scheme BeautyCamMVP -destination "$DEST" build-for-testing
xcodebuild -workspace BeautyCamMVP.xcworkspace -scheme BeautyCamMVP -destination "$DEST" \
  -only-testing:BeautyCamMVPTests -resultBundlePath build/unit.xcresult test-without-building
# Only when the change touches UI (anything a user sees or taps):
xcodebuild -workspace BeautyCamMVP.xcworkspace -scheme BeautyCamMVP -destination "$DEST" \
  -only-testing:BeautyCamMVPUITests -resultBundlePath build/ui.xcresult test-without-building
xcrun xcresulttool export attachments --path build/ui.xcresult --output-path build/screenshots
```

- Build and unit tests are always required.
- A UI change also needs end-to-end XCUITest coverage: add or extend a test in `UITests/` that taps or drags through the changed flow, and attach screenshots with `XCTAttachment(screenshot:)` and `lifetime = .keepAlways`.
- The app launched with `-uiTesting` skips camera capture, because the simulator has no camera.
- Never commit screenshots, `.xcresult` bundles or other build output; `build/` is ignored.

## The PR description

- Before / After, how you verified it, and the Linear issue link.
- A Checks section: build, unit tests and UI tests, each passed / failed / not run, with test counts.
- For a UI change, the key screenshots from `build/screenshots`. Upload them as assets of the `ci-screenshots` prerelease, named `<issue-key>-<name>.png`, and embed the asset links:

```bash
gh release view ci-screenshots >/dev/null 2>&1 || gh release create ci-screenshots --prerelease --title "CI screenshots" --notes "Screenshots attached to agent PRs. Not a release."
gh release upload ci-screenshots build/screenshots/*.png --clobber   # rename files to <issue-key>-<name>.png first
```

## Code

- Use current APIs: Swift concurrency, SwiftUI, Metal and AVFoundation as of iOS 17. No deprecated APIs.
- Follow the research recommendations in ICEres/research `projects/beauty-cam/` (for skin smoothing: high-pass skin smoothing with a soft face mask).
- Identifiers, file names, comments and accessibility identifiers are English. User-facing strings may be Chinese.
