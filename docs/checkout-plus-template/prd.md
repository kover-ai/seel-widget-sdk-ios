# PRD: Native SDK Checkout+ template
Slug: checkout-plus-template   Owner: Travis   Status: draft
Lens: customer (merchant Torrid) and business (native app attach)   Ownership: owned (pod-owned SDK repos; public API change goes to Ashwin review)
Source: Torrid native app launch; Figma liQEy4s9rcLtlHYjZm4gKo page APPROVED (1:7); design lane report ~/.tstack/runs/torrid-sdk-template/result.md; gate 1 answers in the lane brief (Travis 12/11).

## Problem (the user's view, with evidence)
Torrid wants Seel's Worry-Free Purchase design in its native iOS (UIKit) and Android (Compose) apps as a starting template it copies and iterates on without coming back to Seel. Today (confirmed on origin/main iOS 2193d71, Android 3bed7b5): the iOS layout-provider protocols are internal and SeelWFPView picks its layout from a private factory, so a host cannot supply its own card; Android's provider interfaces are public but SeelWFPView has no setter; neither SDK has a Checkout+ two-button view, a theme, or brand tokens. The Figma bag and checkout frames need an info card, a Checkout+ pair (enabled, disabled with reason), a checkout checkbox card and a read-only review card.

## Solution (the user's view)
Both SDKs gain: (1) a host-injected widget layout and info layout; (2) a SeelTheme (colours, fonts, corner radius, Checkout+ copy) with a default preset matching Seel's web Checkout+ design; (3) a SeelCheckoutPlusView (Checkout+ and Checkout buttons) driven by host state with callbacks; Android adds a Compose wrapper. Each Example app gains a Torrid template: a Torrid theme preset, Torrid card layouts, and bag + checkout screens, proved with screenshots against Figma.

## Value case
Value: no figure. Torrid is a merchant integration in flight; the template unblocks Seel in its native apps (where the SFCC cartridge does not reach, per memory torrid-android-app-stack). No GMV or attach figure was given, so priority is not set from value; the brief sets today as the target.
Commitment: verbal (0.4), from the Torrid integration thread via Travis.
Metric: Torrid app build shows the Seel bag card and Checkout+ pair on their test build; baseline none (no Seel in the apps), target both apps by Torrid's app release, measured by Torrid's test build screenshot (no query exists; native attach shows in quote events with device_platform ios/android once live).
Kill criteria: if Ashwin rejects public layout injection as SDK API by 2026-12-18, fall back to a server quote type (`torrid-wfp`) with SDK-owned layouts.
Needed-by: today 2026-12-11 for the PRs (Travis), release after Ashwin review.

## User stories
1. As a Torrid app developer, I want to plug my own card layout into SeelWFPView, so that the Seel card matches my bag screen.
2. As a Torrid app developer, I want a Checkout+ view I can theme, so that my bag shows "CHECKOUT+ | total" and "CHECKOUT | subtotal" in my brand.
3. As a shopper with a mixed ship + store pickup cart, I want Checkout+ disabled with the reason, so that I know why I cannot add Worry-Free Purchase.
4. As a Seel engineer, I want a default theme matching Seel's web Checkout+, so that any merchant gets a sane look without a preset.

## Decisions
- Layout injection is per-view, host-supplied; it bypasses the quote-type factory and survives quote type changes. Default behaviour unchanged when nothing is injected.
- Theme is a value type (iOS struct, Android immutable class + builder); fonts are host-injected tokens; no brand font ships in the SDK.
- Checkout+ view never owns opt-in state or navigation; labels come from copy templates resolved against live subtotal + quote price.
- Torrid preset and Torrid layouts live in the Example apps, not the SDK (no merchant names in SDK public API).
- Public surface marked experimental in docs.

## Testing decisions
Highest seams: pure label resolution (unit), view rendering from state (unit, iOS XCTest on CI simulator, Android Robolectric), injection behaviour on SeelWFPView (unit), screenshots (iOS XCTest render on CI; Android Paparazzi on the JVM).

## Rollout
PR per repo to main, reviewers ashwin-seelinc (+ zhangqingming-fe on Android). No merge, tag, pod push or Maven publish by agents. Torrid consumes after a release cut by Ashwin. Rollback: the new API is additive; reverting the PR restores today's behaviour.

## Out of scope
Server-driven theme, a `torrid-wfp` quote type, PDP banner provider, bundling Torrid's font, SwiftUI wrapper, release/tag/publish, pixel match of the learn-more modal.

## Open questions
1. (not blocking) Which extra_info keys carry Torrid's copy (cart subtitle, row titles and captions, checkout summary): Torrid widget copy config in Hub, owner Travis.
2. (not blocking) Torrid policy figures ($6.00 fee waived, 90 vs 60 days): owner Travis with Torrid.

## Handoff (for the spec)
Modules: layout-injection | host supplies widget + info layouts | none; theme | tokens + copy | none; checkout-plus-view | two-button view | theme; template | Torrid example screens + screenshots | all three
Repos touched: kover-ai/seel-widget-sdk-ios | main | y; kover-ai/seel-widget-sdk-android | main | y
Contract changes: new public SDK API (contract.md); no backend, config or schema change
Ops prerequisites: none
Verification: CI green (iOS), Gradle tests + Paparazzi green (Android), screenshots vs Figma frames in each PR body

Plan review: FIX applied round 1, diff-only re-check PASS, reviewer sonnet, 2026-12-11
