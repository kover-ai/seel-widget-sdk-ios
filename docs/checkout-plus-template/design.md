# Design: Native SDK Checkout+ template (checkout-plus-template)

## Modules
1. layout-injection: SDK. Host supplies a widget layout and an info layout per SeelWFPView; factory by quote type stays the default. iOS needs visibility changes + two properties; Android needs two setters + a Compose param pair.
2. theme: SDK. SeelTheme tokens + SeelCheckoutPlusCopy, default preset from Seel's web Checkout+ (shopify-scripts-solution projects/worry-free-purchase/widget/card/template-checkout-plus-container.js + index.css).
3. checkout-plus-view: SDK. Pure label resolution + a two-button view (Android adds a Compose wrapper). Depends on theme.
4. template: Example apps. Torrid theme preset, Torrid cart card + checkout card layouts on the public API, bag + checkout screens, screenshots. Depends on 1-3.

## Data flow
Host builds QuotesRequest -> SeelWFPView.setup -> quotes API -> QuotesResponse -> injected layout renders card; SeelWFPView optedIn callback -> host state holder (single optedIn) -> SeelCheckoutPlusState (subtotal, quotePrice, productName, optedIn, isEligible, reason) -> SeelCheckoutPlusView -> button tap -> host sets optedIn and navigates.
No downstream writes: the work adds UI only. The existing quote POST and opt-out user-config POST are unchanged.

## Failure modes
- Quote error or rejected: card hidden (existing behaviour), Checkout+ hidden (rule 2), plain Checkout stays, so checkout is never blocked.
- Quote in flight: Checkout+ disabled with an indicator (rule 1).
- Injected provider + quote type change: custom provider kept (contract 1.1 / 1.2).
- Android rotation with info screen open: info provider kept (cleared only when finishing); process death falls back to the factory layout.
- Compose recomposition: setLayoutProvider same instance is a no-op, so no rebuild loop.

## Rollback
Additive API only; revert the PR. Hosts that inject nothing see today's behaviour.

## Test seams
- Label resolution: pure function, unit tests both platforms (money rounding, each rule, placeholders).
- View: iOS XCTest (CI simulator), Android Robolectric: visibility, enabled, callbacks, tap target heights, accessibility.
- Injection: SeelWFPView with a spy provider: build/update called, type change keeps it, nil restores factory, info screen uses custom provider.
- Theme: default contrast pairs >= 4.5:1.
- Screenshots: iOS XCTest render printed to the CI log (gate answer 12/11: CI-only, no Xcode locally); Android Paparazzi.

## Environment limits (confirmed 12/11)
No Xcode on the laptop (Command Line Tools only, 4.1 GB disk free): iOS compiles and tests only on GitHub Actions (ci.yml, macos-26, runs on every pull_request). Slice PRs into the integration branch give CI per slice. The Example app (CocoaPods) is not built anywhere; its Torrid files are also compiled by a package test target so CI proves them.
Android: JDK 17 (/opt/homebrew/opt/openjdk@17) + Android SDK 34 local; `./gradlew` works offline; Paparazzi needs one online resolve.
