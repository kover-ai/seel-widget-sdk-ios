# Tickets: Native SDK Checkout+ template (round 2, after plan review FIX)

Linear: project P-WFL-32. Parents WFL-672 (iOS), WFL-673 (Android). Sub-branch names use the CHILD key: e.g. iOS 1 = feature/WFL-674-layout-injection (the WFL-672/WFL-673 prefixes below are superseded by the child key).

Integration branches (cut from origin/main, first commit = docs/checkout-plus-template/): iOS `feature/WFL-672-checkout-plus-template`, Android `feature/WFL-673-checkout-plus-template`. Each ticket = sub-branch `feature/<key>-<what>` off it (or off its parent's head where stated), slice PR back into it (iOS slice PRs are what run CI). Final PR per repo: integration branch -> main with reviewers per brief, never merged by agents.
All levels standard (new public API and UI; labels are display only, no money moves). Builder model sonnet.
Every ticket that adds public API: doc comment on each new public type contains the word "experimental", and the README gains or extends a "(experimental)" section for it; the slice runs `grep -L experimental <new public files>` and expects no output.

Rule enforcement map: decimal rounding (contract 2.4) = iOS 3 / Android 3 tests; null no-op (1.1/1.2) = iOS 1 / Android 1 tests; no hardcoded policy copy (4.2) = iOS 5 / Android 5 grep; holder drops the row on quote loss (4.3) = iOS 6 / Android 6 tests; contrast (2.1, 4.1) = iOS 2/5, Android 2/5 tests.

---
## iOS 1: (WFL-674) [FE] Let host apps inject their own widget and info layouts
Branch `feature/WFL-672-layout-injection`. Contract 1.1. Blocked by: None.
- [ ] Spy provider assigned to `customLayoutProvider`: gets `buildLayout` once and `updateLayout` with current state.
- [ ] With the spy set, `applyQuoteResult(.success)` with a "seel-wfp" quote then an "ebth-wfp" quote keeps the spy (buildLayout count stays 1, updateLayout gets the new quote).
- [ ] `customLayoutProvider = nil` after the spy rebuilds with the factory (subviews replaced; spy gets no more calls). Negative: on a fresh view, `= nil` twice and re-assigning the same spy instance cause zero extra `buildLayout`.
- [ ] Spy info provider in `customInfoLayoutProvider`: the info view controller built by `displayInfo` uses it (spy `buildLayout` runs on `loadViewIfNeeded()`, `modalPresentationStyle` equals the spy's).
- [ ] New test target `SeelWidgetPublicAPITests` in Package.swift, path `Tests/SeelWidgetPublicAPITests` (plain `import SeelWidget`, no @testable) constructs WFPWidgetLayoutData / WFPWidgetLayoutActions / WFPInfoLayoutActions with public inits and conforms a class to both protocols.
- [ ] Probe for the screenshot channel: test helper `SnapshotLog.emit(name:view:)` (in the test target) renders a 40x20 red view and prints one line `SEEL_SNAPSHOT probe <base64 png>`; the lead decodes it from `gh run view --log` before iOS 7 starts.
- [ ] Existing tests pass unchanged. README "Custom layouts (experimental)".
Done when: CI green on the slice PR, new test names in the log, probe line decodes to a PNG.
Test plan: XCTest via @testable with spy providers (automated); compile-time public check; would fail if the factory replaces the spy on a type change (count assert) or a nil set rebuilds (count assert).

## iOS 2: (WFL-675) [FE] Add a theme with Seel's default look
Branch `feature/WFL-672-theme`. Contract 2.1, 2.2 (without `checkoutPlusCopy`, added by iOS 3). Blocked by: None.
- [ ] `SeelTheme.default` values equal contract 2.1 (colours by RGBA hex, fonts by pointSize + weight).
- [ ] Every default pair in 2.1 has contrast >= 4.5 (WCAG helper in tests); negative: white on white = 1.0.
- [ ] Value semantics: mutating a copy leaves `SeelTheme.default` unchanged.
Done when: CI green with the theme tests in the log.
Test plan: XCTest unit (automated); fails if a default drifts or a pair drops below 4.5.

## iOS 3: (WFL-676) [FE] Resolve Checkout+ button labels from copy templates and live amounts
Branch `feature/WFL-672-checkout-plus-labels` off iOS 2's head. Contract 2.4, 3.1, 3.2. Blocked by: iOS 2.
Adds `SeelCheckoutPlusCopy`, `SeelCheckoutPlusState`, the `SeelTheme.checkoutPlusCopy` field and the pure `SeelCheckoutPlusLabels.resolve`.
- [ ] Rules 1-4 one test each with subtotal 211.87, price 1.98, USD, Torrid copy: rule 4 = `CHECKOUT+ | $213.85` / `$211.87 + $1.98 Worry-Free Purchase®` / `CHECKOUT | $211.87`.
- [ ] Rounding (decimal, half-up): 0.1 + 0.2 = `$0.30`; subtotal 0.125 price 0 = `$0.13`; subtotal 2.675 price 0 = `$2.68`.
- [ ] Unknown `{foo}` stays; nil productName uses defaultProductName; loading with nil price on default copy gives `Checkout + Protection` (single spaces, no dangling text).
- [ ] `SeelCheckoutPlusCopy()` defaults equal 2.4.
Done when: CI green with these tests listed.
Test plan: pure XCTest (automated); fails if {total} uses binary double rounding (2.675 case) or half-even (0.125 case).

## iOS 4: (WFL-679) [FE] Add the Checkout+ two-button view
Branch `feature/WFL-672-checkout-plus-view` off iOS 3's head. Contract 3.3. Blocked by: iOS 3.
- [ ] Rule 2 hides Checkout+ (`isHidden`), Checkout visible; rule 3 Checkout+ `isEnabled == false` and `.touchUpInside` fires no `onCheckoutPlus`; rule 4 tap fires `onCheckoutPlus` once; Checkout tap fires `onCheckout` once in every rule; rule 1 shows a running activity indicator.
- [ ] At 390pt width each button frame height >= 44; disabled traits contain `.notEnabled`; accessibilityLabel = title + ", " + subtitle; `optedIn` adds `.selected`.
- [ ] Setting `theme` re-renders colours (primary bg = theme primaryButtonBackground; disabled = disabledButtonBackground).
- [ ] README "Checkout+ view (experimental)".
Done when: CI green with these tests listed.
Test plan: XCTest view tests on the CI simulator (automated); fails if a disabled button calls back.

## iOS 5: (WFL-682) [FE] Add the branded theme preset and card layouts to the example
Branch `feature/WFL-672-example-layouts` off the integration branch after iOS 1 and iOS 4 merge. Contract 4.1, 4.2, 4.4, 4.3 (target layout bullet). Blocked by: iOS 1, iOS 4.
- [ ] Package.swift: target `ExampleTemplate` (path `Example/SeelWidget/Torrid`) and test target `ExampleTemplateTests` (path `Example/TemplateTests`) per contract 4.3; files under Torrid/ import only UIKit + SeelWidget, iOS 13 API, no SnapKit; `grep -rn "@testable" Example/SeelWidget/Torrid` is empty.
- [ ] `TorridTheme` preset = contract 4.1; contrast test on its pairs (primary, secondary, disabled, textSecondary on card and header, link) all >= 4.5.
- [ ] Cart card with the fixture (4.4): header "Worry-Free Purchase® for $1.98", subtitle from widget_disclaimer, 3 rows title + caption, SF Symbol icons, Learn more button height >= 44 calling onInfoTapped, "Powered by Seel" >= 10pt. Quote nil or rejected = hidden; loading with no quote = header with indicator.
- [ ] Checkout card: checkbox mode (checkbox tap target >= 44, accessibility value checked/unchecked, toggles via onToggleChanged), readOnly mode (no checkbox); body from coverage_details_text[0].
- [ ] `grep -rnE '\$6\.00|90-day|60 days|ship to your home' Example/SeelWidget/Torrid --include=*.swift | grep -v TorridFixtures.swift` is empty.
Done when: CI green with the template tests listed.
Test plan: XCTest render tests through a real SeelWFPView with `customLayoutProvider` and `applyQuoteResult(fixture)` (automated); fails if a Torrid file needs an internal symbol (ExampleTemplate would not compile).

## iOS 6: (WFL-685) [FE] Add the branded bag and checkout screens with one opt-in state
Branch `feature/WFL-672-example-screens` off iOS 5's head. Contract 4.3. Blocked by: iOS 5.
- [ ] `TorridBagState` (one optedIn): Checkout+ tap sets true, Checkout tap sets false; Worry-Free row only when opted in and a priced quote exists; total = subtotal (+ price when opted in); mixed cart = isEligible false with host reason `{name} is only available when all items ship to your home.`; optedIn true then quote error or rejected = no row, total = subtotal, Checkout+ hidden.
- [ ] Bag and checkout/review view controllers built from the state (scenarios ship-only, opted in, mixed, loading, error selectable by a segmented control).
- [ ] Example app: the Torrid files added to SeelWidget.xcodeproj (file refs + SeelWidget_Example Sources phase) and one "Torrid template" button in ViewController; `ExampleTemplateTests` has a test reading `Example/SeelWidget.xcodeproj/project.pbxproj` (via #filePath) asserting each `Example/SeelWidget/Torrid/*.swift` name appears in a PBXFileReference and in a PBXBuildFile line.
Done when: CI green with holder and pbxproj tests listed.
Test plan: XCTest on the holder and the pbxproj check (automated); fails if a Torrid file is missing from the app project or the row survives a quote loss.

## iOS 7: (WFL-687) [FE] Render the template screenshots on CI
Branch `feature/WFL-672-example-snapshots` off iOS 6's head. Contract 5. Blocked by: iOS 6 (and the iOS 1 probe decoding).
- [ ] `SnapshotLog` lines for: checkout-plus-default, checkout-plus-torrid-enabled, checkout-plus-torrid-opted-in, checkout-plus-torrid-disabled, checkout-plus-torrid-loading, checkout-plus-torrid-no-quote, torrid-bag-ship-only, torrid-bag-mixed-cart, torrid-checkout-opted-in, torrid-checkout-opted-out, torrid-review (390pt wide, @3x, each asserts non-zero size).
Done when: CI green and 11 lines decode to PNGs locally. The emit call is replaced by a render-only assertion in the Verify cleanup.

---
## Android 1: (WFL-677) [FE] Let host apps inject their own widget and info layouts
Branch `feature/WFL-673-layout-injection`. Contract 1.2. Blocked by: None.
- [ ] Spy via `setLayoutProvider`: buildLayout once + updateLayout; same instance again = no new buildLayout; on a fresh view `setLayoutProvider(null)` twice = zero buildLayout beyond the initial factory build.
- [ ] Type change keeps the spy: seam = MockWebServer serving two quote JSONs of different `type` through `setup` / `updateWidgetWhenChanged` (prior art `CallbackThreadTest`, `TestSupport.awaitWhileIdlingMain`); buildLayout count stays 1.
- [ ] null after the spy rebuilds with the factory; spy gets no more calls.
- [ ] Info: `displayInfo` writes the provider (null when unset) next to the static callbacks; Robolectric `buildActivity` uses the custom provider; recreate (not finishing) then tap opt-in fires the opt-in callback; finish + destroy clears provider and callbacks; a second view without a provider gets the factory layout.
- [ ] Compose `SeelWFPWidget(..., layoutProvider = p)` applies p; omitted = no rebuild across recompositions.
- [ ] Existing widget and widget-compose tests pass. README "Custom layouts (experimental)".
Done when: `JAVA_HOME=/opt/homebrew/opt/openjdk@17 ./gradlew :widget:testDebugUnitTest :widget-compose:testDebugUnitTest` green with the new test names in the output.
Test plan: Robolectric at the SeelWFPView, activity and Compose seams (automated); fails on a rebuild loop (count), a factory swap on type change, or a dropped opt-in after rotation.

## Android 2: (WFL-678) [FE] Add a theme with Seel's default look
Branch `feature/WFL-673-theme`. Contract 2.1, 2.3 (without copy). Blocked by: None.
- [ ] `SeelTheme.defaultTheme()` = contract 2.1; contrast >= 4.5 for each pair (JUnit WCAG helper), negative white on white = 1.0; `toBuilder().setAccent(RED).build()` leaves the default unchanged.
Done when: `./gradlew :widget:testDebugUnitTest` green with theme tests listed.

## Android 3: (WFL-680) [FE] Resolve Checkout+ button labels from copy templates and live amounts
Branch `feature/WFL-673-checkout-plus-labels` off Android 2's head. Contract 2.4, 3.1, 3.2. Blocked by: Android 2.
- [ ] Same cases as iOS 3 (rules 1-4, 0.1+0.2 = $0.30, 0.125 = $0.13, 2.675 = $2.68 via BigDecimal.valueOf HALF_UP, unknown placeholder kept, nil productName, loading nil price collapses spaces, copy defaults).
Done when: `./gradlew :widget:testDebugUnitTest` green with these tests listed.

## Android 4: (WFL-681) [FE] Add the Checkout+ two-button view and its Compose wrapper
Branch `feature/WFL-673-checkout-plus-view` off Android 3's head. Contract 3.3. Blocked by: Android 3.
- [ ] Robolectric: rule 2 primary GONE; rule 3 disabled and performClick fires nothing; rule 4 fires once; Checkout fires once in every rule; rule 1 shows a ProgressBar.
- [ ] Heights >= 48dp at 390dp; contentDescription title + ", " + subtitle; optedIn = isSelected.
- [ ] Compose `SeelCheckoutPlus(...)` renders and forwards clicks (Robolectric compose test). README section.
Done when: `./gradlew :widget:testDebugUnitTest :widget-compose:testDebugUnitTest` green with these tests listed.

## Android 5: (WFL-683) [FE] Add the branded theme preset and card layouts to the example
Branch `feature/WFL-673-example-layouts` after Android 1 and Android 4 merge. Contract 4.1, 4.2, 4.4. Blocked by: Android 1, Android 4.
- [ ] Example module: kotlin-android, Compose (compiler 1.5.4), `-Xskip-metadata-version-check`, depends on widget-compose, testImplementation junit + Robolectric 4.11.1 + androidx.test core.
- [ ] `TorridTheme` = 4.1 with a contrast test; cart and checkout providers under `example/.../torrid/` on public API; vector drawable icons; Robolectric tests inflate each provider with the fixture and assert header text, 3 rows, no checkbox in review mode, hidden on null/rejected, Learn more and checkbox >= 48dp.
- [ ] Grep for hardcoded policy copy outside `TorridFixtures.kt` is empty.
Done when: `./gradlew :example:testDebugUnitTest` green with the provider tests listed.

## Android 6: (WFL-686) [FE] Add the branded bag and checkout Compose screens with one opt-in state
Branch `feature/WFL-673-example-screens` off Android 5's head. Contract 4.3. Blocked by: Android 5.
- [ ] `TorridBagState` holder tests (same cases as iOS 6 incl. quote loss); bag + checkout/review composables take the widget as a slot; `LayoutProviderPreview` AndroidView helper renders a provider with a fixture; MainActivity "Torrid template" button launches the Compose activity (registered in the manifest).
Done when: `./gradlew :example:testDebugUnitTest :example:assembleDebug` green.

## Android 7: (WFL-688) [FE] Record the template screenshots with Paparazzi
Branch `feature/WFL-673-example-snapshots` off Android 6's head. Contract 5. Blocked by: Android 6.
- [ ] Paparazzi (1.3.5, PIXEL_5) goldens for the same 11 names as iOS 7 under `example/src/test/snapshots/images/`.
Done when: `./gradlew :example:recordPaparazziDebug` writes 11 PNGs and `:example:verifyPaparazziDebug` is green. Content proof = the lead's Figma comparison (record/verify alone cannot fail on content).

---
## Verify: (WFL-684) [Verify] Compare both templates with Figma and open the release PRs
Lead: decode/collect the 11 PNGs per platform, compare to Figma frames (Component 261:7653, Cart 2.0/3.0/1.0, Checkout 1.0/1.2/1.3), push them to `assets/checkout-plus-template` and embed via blob ?raw=true URLs, strip the iOS log print (render assertion stays), delete `docs/checkout-plus-template/` in the last commit, final reviewer pass per repo, open the two main PRs with reviewers, link each other.
Done when: both PRs open with screenshots rendering and reviewers requested. Blocked by: iOS 7, Android 7.
