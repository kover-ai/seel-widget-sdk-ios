# Contract: Native SDK Checkout+ template (checkout-plus-template)

Frozen interface for both SDK repos. A change is agreed first (gate 3), then mirrored here and in each repo's `docs/checkout-plus-template/contract.md`.
All new public API is documented as **experimental** (may change before the next minor release) in its doc comment and README section.

## 1. Layout injection

### 1.1 iOS (kover-ai/seel-widget-sdk-ios)
Made `public` (no rename, no behaviour change for existing callers):
- `protocol WFPWidgetLayoutProvider` with `var defaultShowDisclaimer: Bool { get }`, `func buildLayout(in container: UIView, actions: WFPWidgetLayoutActions)`, `func updateLayout(in container: UIView, data: WFPWidgetLayoutData)`.
- `struct WFPWidgetLayoutData`: every existing field becomes `public let`; add `public init(quoteResponse:loading:toggleStyle:toggleIsOn:normalBackgroundColor:selectedBackgroundColor:disabledBackgroundColor:showDisclaimer:)` (same order as today).
- `struct WFPWidgetLayoutActions`: `public let onInfoTapped`, `onToggleChanged`, `onDisabledTapped`; add a `public init` in the same order.
- `protocol WFPInfoLayoutProvider` with `var preferredPresentationStyle: UIModalPresentationStyle { get }` (public default `.overFullScreen` in a public extension) and `func buildLayout(in viewController: UIViewController, quoteResponse: QuotesResponse?, actions: WFPInfoLayoutActions)`.
- `struct WFPInfoLayoutActions`: `public let onClose, onOptIn, onNoNeed, onPrivacyPolicy, onTerms`; add a `public init` in that order.
- The factories, built-in layouts (Default*, EBTH*), `ClosureTarget` and `UIButton.addTapHandler` stay internal. PDP banner provider stays internal.

New on `SeelWFPView`:
- `public var customLayoutProvider: WFPWidgetLayoutProvider?`
  - Setting a value tears down the current layout and builds the given provider, then pushes current state (same as `rebuildLayout`).
  - While non-nil, a quote whose `type` differs from the previous one does NOT replace it (only refreshes it).
  - Setting `nil` after a custom provider rebuilds with the factory provider for the current quote's `type`. Setting `nil` while none is set, or the same instance again (`===`), does nothing (no rebuild). The property is constrained to class providers for that identity check: `WFPWidgetLayoutProvider` becomes `AnyObject`-bound (all built-in layouts are final classes already).
- `public var customInfoLayoutProvider: WFPInfoLayoutProvider?`
  - When non-nil, the info screen opened by `onInfoTapped` uses it for layout and for `modalPresentationStyle`; when nil, the factory by quote type as today.

### 1.2 Android (kover-ai/seel-widget-sdk-android)
Interfaces and data classes are already public; no visibility change. New on `com.seel.widget.ui.SeelWFPView`:
- `public void setLayoutProvider(@Nullable WFPWidgetLayoutProvider provider)`
  - Same instance as the current custom provider = no-op (Compose `update` calls it on every recomposition).
  - Different non-null instance = remove all child views, `buildLayout` with it, then `refreshLayout`.
  - While a custom provider is set, a quote whose `type` differs does NOT replace it.
  - `null` after a custom provider = rebuild with `WFPWidgetLayoutFactory.provider(<current quote type>)`. `null` while no custom provider is set = no-op (the Compose wrapper passes its default `null` on every recomposition, so this must never rebuild).
- `public void setInfoLayoutProvider(@Nullable WFPInfoLayoutProvider provider)`
  - Stored on the view; when the info screen opens, `SeelWFPInfoActivity` uses it instead of `WFPInfoLayoutFactory`. `displayInfo` ALWAYS writes the static provider next to `setStaticCallbacks` (null when the view has none), so one view's provider never leaks into another view's info screen.
  - `SeelWFPInfoActivity.onDestroy` clears the static callbacks and provider only when `isFinishing()`, so a rotation keeps both (today it clears unconditionally, which drops an opt-in tapped after a rotation; this slice fixes that and the PR says so). After process death the activity falls back to the factory and the callbacks are gone (unchanged).
- `widget-compose` `SeelWFPWidget(...)` gains two trailing optional params: `layoutProvider: WFPWidgetLayoutProvider? = null`, `infoLayoutProvider: WFPInfoLayoutProvider? = null`, applied in `update` before the caller's `update` lambda. The caller must `remember` the provider instance.

## 2. Theme

### 2.1 Tokens (both platforms, same names)
| Token | Default value | Why default |
|---|---|---|
| accent | #635BFF | Seel purple (web `.seal-powered span`) |
| primaryButtonBackground | #000000 | web Checkout+ inherits the merchant's button; black/white is Seel's plain-widget default (`.seal-widget-checkout-old`) |
| primaryButtonText | #FFFFFF | same |
| secondaryButtonBackground | #FFFFFF | web outlined secondary |
| secondaryButtonText | #000000 | same |
| secondaryButtonBorder | #000000 | web `.seal-widget-original-checkout` 1px #000 border |
| disabledButtonBackground | #6B6B6B | new (web has no disabled Checkout+), chosen for contrast: 5.33:1 with white |
| disabledButtonText | #FFFFFF | |
| textPrimary | #000000 | |
| textSecondary | #5C5F62 | web benefit tick colour, above 4.5:1 on white |
| cardBackground | #FFFFFF | |
| cardHeaderBackground | #F4F3FF | light accent tint |
| cardBorder | #E0E4FF | web Checkout+ card `.seel-solution-checkout .seal-widget-container` border |
| link | #4B44C9 | accent darkened so it passes 4.5:1 on white |
| buttonCornerRadius | 4 (pt / dp) | |
| cardCornerRadius | 8 (pt / dp) | web card radius 8px |
| fonts.title | system 12 bold | web Checkout+ card `.seel-solution-checkout .seal-title` 12px bold |
| fonts.body | system 14 regular | |
| fonts.caption | system 12 regular | web `.seal-benefit` |
| fonts.buttonTitle | system 14 medium | web Checkout+ buttons 14px |
| fonts.buttonSubtitle | system 12 regular | |

Every default text/background pair (primaryButtonText on primaryButtonBackground, disabledButtonText on disabledButtonBackground, textPrimary, textSecondary and link on cardBackground, secondaryButtonText on secondaryButtonBackground) has a WCAG contrast ratio of at least 4.5:1; a unit test enforces it.

### 2.2 iOS shape
```swift
public struct SeelTheme {
    public struct Colors { public var accent: UIColor ... (all colour tokens) ; public init() /* defaults */ }
    public struct Fonts { public var title, body, caption, buttonTitle, buttonSubtitle: UIFont; public init() /* defaults */ }
    public var colors: Colors
    public var fonts: Fonts
    public var buttonCornerRadius: CGFloat
    public var cardCornerRadius: CGFloat
    public var checkoutPlusCopy: SeelCheckoutPlusCopy
    public init()                       // == SeelTheme.default
    public static var `default`: SeelTheme { get }
}
```
Hosts customise by copying and mutating: `var t = SeelTheme.default; t.colors.accent = ...`.

### 2.3 Android shape (Java, package `com.seel.widget.theme`)
`public final class SeelTheme` immutable: getters for every token (`@ColorInt int getAccent()` ..., `Typeface getTitleTypeface()` + `float getTitleTextSizeSp()` for each font token, `float getButtonCornerRadiusDp()`, `float getCardCornerRadiusDp()`, `SeelCheckoutPlusCopy getCheckoutPlusCopy()`), `public static SeelTheme defaultTheme()`, `public Builder toBuilder()`, `public static final class Builder` with a setter per token and `build()`. Font tokens are `Typeface` + size in sp; default `Typeface.DEFAULT` / `Typeface.DEFAULT_BOLD`, medium = `Typeface.create("sans-serif-medium", Typeface.NORMAL)`.

### 2.4 Checkout+ copy (part of the theme)
`SeelCheckoutPlusCopy` (iOS struct with public vars + public init; Android immutable class + builder):
| Field | Default | Meaning |
|---|---|---|
| primaryTitle | `Checkout + {price} {name}` | Checkout+ button line 1 |
| primarySubtitle | nil | optional line 2 |
| disabledTitle | nil | line 1 when not eligible; nil = primaryTitle |
| secondaryTitle | `Checkout without {name}` | plain Checkout button |
| defaultProductName | `Protection` | used for {name} when state.productName is nil or empty |

Placeholders: `{price}` = quote price, `{subtotal}` = cart subtotal, `{total}` = subtotal + price, `{name}` = product name. `{total}` is computed in decimal, never binary: iOS `Decimal(string: String(subtotal))! + Decimal(string: String(price))!` then `NSDecimalRound(..., 2, .plain)`; Android `BigDecimal.valueOf(subtotal).add(BigDecimal.valueOf(price)).setScale(2, RoundingMode.HALF_UP)`. Each amount (also `{price}` and `{subtotal}`, rounded the same way first) is then formatted with the SDK's existing money formatter (`formatMoney` / `FormatMoney.formatMoney`) in `state.currency`. A known placeholder whose value is nil (e.g. `{price}` while loading) renders as empty, then runs of spaces collapse to one and the text is trimmed. An unknown placeholder is left as typed.

## 3. Checkout+ view

### 3.1 State
`SeelCheckoutPlusState` (iOS struct, Equatable, public vars + public init with defaults; Android immutable class + builder):
| Field | Type | Meaning |
|---|---|---|
| subtotal | Double | cart amount the plain Checkout charges, host computed |
| currency | String | ISO 4217, e.g. USD |
| quotePrice | Double? | Seel price from the accepted quote; nil = no usable quote |
| isLoading | Bool | a quote request is in flight |
| productName | String? | quote `extra_info.widget_title`, e.g. "Worry-Free Purchase®" |
| optedIn | Bool | host's single source of truth; the view only reflects it (accessibility selected state) |
| isEligible | Bool | host rule, e.g. false for a mixed ship + store pickup cart |
| ineligibleReason | String? | shown as the Checkout+ second line when not eligible |

### 3.2 Resolution (pure function, unit-tested on both platforms)
`SeelCheckoutPlusLabels.resolve(copy, state) -> Resolved { primaryVisible, primaryEnabled, primaryLoading, primaryTitle, primarySubtitle?, secondaryTitle }`, rules in order:
1. `isLoading` = primary visible, disabled, loading indicator, title `disabledTitle ?? primaryTitle` resolved with the nil-placeholder rule (s2.4), no subtitle.
2. not loading and `quotePrice == nil` = primary hidden; secondary only.
3. `quotePrice != nil` and `!isEligible` = primary visible, disabled, disabled colours, title `disabledTitle ?? primaryTitle`, subtitle `ineligibleReason ?? primarySubtitle`.
4. otherwise primary visible, enabled, title `primaryTitle`, subtitle `primarySubtitle`.
The secondary button is always visible and enabled; its title is `secondaryTitle` resolved.

### 3.3 View
- iOS `public final class SeelCheckoutPlusView: UIView` with `public var theme: SeelTheme` (default `.default`), `public var state: SeelCheckoutPlusState` (re-renders on set), `public var onCheckoutPlus: (() -> Void)?`, `public var onCheckout: (() -> Void)?`, `public init(frame:)`. Vertical stack: Checkout+ above Checkout, 8pt gap.
- Android `public class SeelCheckoutPlusView extends LinearLayout` (package `com.seel.widget.ui`) with `setTheme(SeelTheme)`, `setState(SeelCheckoutPlusState)`, `setOnCheckoutPlusClickListener(@Nullable Runnable)`, `setOnCheckoutClickListener(@Nullable Runnable)`.
- Android Compose (`widget-compose`): `@Composable fun SeelCheckoutPlus(state: SeelCheckoutPlusState, onCheckoutPlus: () -> Unit, onCheckout: () -> Unit, modifier: Modifier = Modifier, theme: SeelTheme = SeelTheme.defaultTheme())` wrapping the view in `AndroidView`.
- A disabled Checkout+ ignores taps (no callback). Each button is at least 44pt (iOS) / 48dp (Android) tall. Accessibility label = title + ", " + subtitle when a subtitle shows; the disabled button reads as not enabled; when `optedIn` the Checkout+ button carries the selected trait/state.
- The view never changes `optedIn`, never navigates and never calls the network.

## 4. Torrid template (Example apps only)

### 4.1 Torrid theme preset (example code)
| Token | Torrid value (from Figma) |
|---|---|
| accent | #5B4CDB (Seel icons) |
| primaryButtonBackground | #222222 |
| primaryButtonText | #FFFFFF |
| secondaryButtonBackground / Text / Border | #FFFFFF / #000000 / #000000 |
| disabledButtonBackground | #707070 (Figma grey is lighter; darkened to keep 4.5:1, noted in the PR) |
| textPrimary / textSecondary | #000000 / #666666 |
| cardHeaderBackground | #EEEBFF |
| cardBorder | #D6D6D6 |
| link | #000000 (underlined) |
| buttonCornerRadius / cardCornerRadius | 2 / 2 |
| fonts | system fonts; one marked line where Torrid injects its brand font |
| copy | primaryTitle `CHECKOUT+ \| {total}`, primarySubtitle `{subtotal} + {price} {name}`, disabledTitle `CHECKOUT+`, secondaryTitle `CHECKOUT \| {subtotal}` |

### 4.2 Torrid layouts (example code, built only on the public API above)
- Cart info card (`WFPWidgetLayoutProvider`): header band (cardHeaderBackground) with accent icon + "{widget_title} for {price}" (fonts.title) and `extra_info.widget_disclaimer` (fonts.caption); one row per `extra_info.display_widget_text` entry split on the first "\n" into title (fonts.body) and caption (fonts.caption, textSecondary) with an accent vector icon per row (returns, extra days, shipping; cycles if more rows); footer "Learn more" (underlined, tap target at least 44pt / 48dp, calls `onInfoTapped`) and "Powered by Seel" (at least 10pt / 10sp). Hidden when there is no quote or the quote is rejected; while loading with no previous quote it shows the header with a loading indicator in place of the price.
- Checkout card (`WFPWidgetLayoutProvider`, mode checkbox or readOnly): checkbox (checkbox mode only, tap target at least 44pt / 48dp, accessibility checkbox role with checked state, calls `onToggleChanged`), "{widget_title} for {price}" (fonts.title), body `extra_info.coverage_details_text[0]` (fonts.caption, textSecondary) followed by an inline "Learn more" link, "Powered by Seel" bottom right.
- Icons: iOS uses SF Symbols (`shippingbox`, `cart`, `truck.box` fallback `shippingbox`) tinted with accent, never the Example asset catalog (the package test target has no resources); Android uses vector drawables in the example's `res/drawable`. Torrid iOS files use iOS 13 API only (no UIAction / primaryAction).
- Learn more on either card opens the SDK's default info screen (unthemed) unless the host sets `customInfoLayoutProvider` / `setInfoLayoutProvider`; a themed info screen is deferred (PR says so).
- Nothing in these layouts hardcodes a policy figure ($6.00, 90, 60 days) or the eligibility sentence: all copy comes from `extra_info`. The example fixture quote carries the Figma copy as placeholder values.

### 4.3 Screens
- Bag: order summary rows (subtotal, Worry-Free Purchase row only when opted in, estimated total), cart info card (SeelWFPView with the injected cart layout), SeelCheckoutPlusView with the Torrid theme. Checkout+ tap = opt in + "navigate"; Checkout tap = opt out + "navigate" (example shows a stub screen or toast).
- Checkout: checkbox card (opted in / out flips the summary row and total), review: read-only card.
- One state holder per platform owns `optedIn`; every label and total is computed from live subtotal + quote price. The holder maps a failed quote (nil) or a rejected quote to `quotePrice = nil` and drops the Worry-Free summary row whatever `optedIn` was, so the total never includes a price for coverage that no longer exists.
- iOS: the Torrid files form their own SwiftPM target `ExampleTemplate` (`path: "Example/SeelWidget/Torrid"`, depends on SeelWidget, not in `products`, so SDK consumers never build it) imported plainly, which proves they use only public API; a test target `ExampleTemplateTests` (`path: "Example/TemplateTests"`) depends on both and may `@testable import SeelWidget` to feed fixtures.
- Scenarios reachable in the example: ship-only (enabled), opted in, mixed cart (disabled; the reason "{name} is only available when all items ship to your home." is host copy in the example, because the eligibility rule is Torrid's), loading, quote error (card and Checkout+ hidden, plain Checkout stays).

### 4.4 Example fixture quote (extra_info placeholders, mirrors the Figma copy)
```json
{"quote_id":"q_torrid_demo","type":"seel-wfp","price":1.98,"currency":"USD","status":"accepted",
 "extra_info":{"widget_title":"Worry-Free Purchase®",
  "widget_disclaimer":"Available only when all items ship to your home.",
  "display_widget_text":["Free returns\nTorrid's $6.00 return fee is waived.","30 extra days to return\n90-day return window, instead of the standard 60 days.","Shipping mishaps (lost, stolen, and damaged packages)\nCovers a refund or free reship."],
  "coverage_details_text":["Covers shipping mishaps (lost, stolen, and damaged packages), free returns, and extended return windows."]}}
```
Bag subtotal in the fixture: 211.87 (so Checkout+ reads `CHECKOUT+ | $213.85` and `$211.87 + $1.98 Worry-Free Purchase®`).

## 5. Screenshots
- iOS: an XCTest in the Swift package renders (via `@testable import SeelWidget` and `applyQuoteResult` with the fixture) the SeelCheckoutPlusView (default theme enabled; Torrid theme enabled, opted in, disabled, loading, no quote) and the Torrid bag + checkout screens at 390pt wide, @3x, and prints each PNG to the test log as one line `SEEL_SNAPSHOT <name> <base64>`. The log print is removed (render kept as a smoke test) before the main PR.
- Android: Paparazzi JVM snapshots (device PIXEL_5) of the same states, golden PNGs committed under `example/src/test/snapshots` (so later changes can run verifyPaparazzi). The example module needs `-Xskip-metadata-version-check` in kotlinOptions because retrofit 2.12 on the test classpath carries Kotlin 2.1 metadata (spike 12/11).

## External fields
| field | source system | entry path | meaning | prod sample |
|---|---|---|---|---|
| price | Seel quotes API (quotes-service) | cart quote | Seel price shown in labels; display only, the host charges it | value 1.5 seen in Tests/SeelWidgetTests/SeelWFPViewQuoteResultTests.swift fixture on iOS main 2193d71 (no Torrid quote exists yet) |
| status | Seel quotes API (quotes-service) | cart quote | accepted shows the card; rejected or unknown hides it | value "rejected" seen in SeelWFPViewQuoteResultTests.testRejectedStatusKeepsTheQuoteButCannotOptIn on iOS main 2193d71 |
