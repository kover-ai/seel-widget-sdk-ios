# Torrid Checkout+ template (iOS)

A working example of the Seel widget skinned for Torrid: a themed cart card, a themed checkout card, and the Checkout+ / Checkout button pair. It is meant to be copied into your app and changed. You should not need Seel to iterate on it.

## 1. What is in this folder

| File | What it is | Use |
|---|---|---|
| `TorridTheme.swift` | `SeelTheme` preset (colours, radii, fonts, button copy) plus small shared card helpers | Copy |
| `TorridCartCardLayout.swift` | Cart info card: header band, benefit rows, "Learn more", "Powered by Seel" | Copy |
| `TorridCheckoutCardLayout.swift` | Checkout card in two modes: `.checkbox` and `.readOnly` | Copy |
| `TorridBagState.swift` | Holder for opted-in, quote and loading; builds the `SeelCheckoutPlusState` and the summary rows | Copy the pattern, wire it to your cart |
| `TorridBagViewController.swift` | Example bag screen: summary, cart card, Checkout+ buttons | Reference only |
| `TorridCheckoutViewController.swift` | Example checkout screen: checkbox card (the screen's one quote request), read-only review card drawn from the holder | Reference only |
| `TorridScreenParts.swift` | Example screen plumbing (scroll view, summary rows) and `TorridQuoteLoader`, which wires a card to the holder | Copy `TorridQuoteLoader`; the rest is reference |
| `TorridFixtures.swift` | Fake quote, fake request, demo subtotal | Reference only, replace with real data |

## 2. Requirements

- SDK: the first release after 1.0.1 that includes `SeelCheckoutPlusView` (Seel will confirm the version). 1.0.1 does not have these APIs.
- iOS 13+. The files use iOS 13 API only.
- SnapKit is an SDK dependency, pulled in by SwiftPM or CocoaPods when you add SeelWidget. The Torrid files do not import it.
- These APIs are marked experimental and may change in a minor release: `SeelTheme`, `SeelCheckoutPlusCopy`, `SeelCheckoutPlusState`, `SeelCheckoutPlusView`, `WFPWidgetLayoutProvider` (with `WFPWidgetLayoutData` and `WFPWidgetLayoutActions`), `SeelWFPView.customLayoutProvider` and `customInfoLayoutProvider`. Pin the SDK version and read the release notes before bumping.

## 3. Copy it in

You do not have access to Seel's repo, so Seel sends you this folder.

1. Add SeelWidget to the app the usual way (see the SDK README) and configure it with your API key.
2. Copy the `.swift` files into your app target.
3. Before you delete `TorridFixtures.swift`, replace its four uses:
   - `TorridBagState.init`: pass your real cart subtotal instead of the `TorridFixtures.bagSubtotal` default.
   - `TorridBagState.apply(_:)` and `TorridScenario`: demo-only scenario switching, delete both.
   - `TorridBagState.checkoutPlusState`: return your own eligibility sentence instead of `TorridFixtures.mixedCartReason(productName:)`.
   - `TorridQuoteLoader.load`: build your real `QuotesRequest` instead of `TorridFixtures.request(subtotal:)`.
4. Rename the `Torrid` prefix if you like.

A fork works too if Seel grants repo access later.

## 4. Theme

All the look lives in one `SeelTheme` built in `TorridTheme.make()`. Start from `SeelTheme.default` and change fields (`rgb` is the private hex helper inside `TorridTheme.swift`; elsewhere use any `UIColor`):

```swift
var theme = SeelTheme.default
theme.colors.accent = rgb(0x5B4CDB)
theme.colors.primaryButtonBackground = rgb(0x222222)
theme.colors.cardBorder = rgb(0xD6D6D6)
theme.buttonCornerRadius = 2
theme.cardCornerRadius = 2
```

Colour tokens (`theme.colors`): `accent`, `primaryButtonBackground`, `primaryButtonText`, `secondaryButtonBackground`, `secondaryButtonText`, `secondaryButtonBorder`, `disabledButtonBackground`, `disabledButtonText`, `textPrimary`, `textSecondary`, `cardBackground`, `cardHeaderBackground`, `cardBorder`, `link`.

Font tokens (`theme.fonts`): `title`, `body`, `caption`, `buttonTitle`, `buttonSubtitle`. To use Torrid's brand font, change the line marked `BRAND FONT` in `TorridTheme.swift`:

```swift
theme.fonts.title = .systemFont(ofSize: 14, weight: .bold) // BRAND FONT: Torrid swaps in its own UIFont here
```

Radii are `buttonCornerRadius` and `cardCornerRadius`. The same theme object goes to both the layouts and the buttons (`SeelCheckoutPlusView.theme`), so the card and the buttons stay in step.

Two constants live on `TorridTheme` instead of `SeelTheme` because only the example uses them: `checkoutCardBackground` (the checkout card fill) and `checkboxBorder`. Whatever you change, keep the contrast: 4.5:1 for text against its background, 3:1 for non-text (checkbox border, card border where it carries meaning). `checkboxBorder` is a grey that clears 3:1 on the card background; the disabled button grey is darkened for 4.5:1 with white text. Re-check both if you change the card background or the button colours.

## 5. Layout providers

A layout provider draws the card inside a `SeelWFPView`. The SDK still does the quote request, the opt-in logic and the info screen. Conform to `WFPWidgetLayoutProvider` (a class-bound protocol):

```swift
public final class TorridCartCardLayout: NSObject, WFPWidgetLayoutProvider {
    public var defaultShowDisclaimer: Bool { true }

    public func buildLayout(in container: UIView, actions: WFPWidgetLayoutActions) {
        onInfoTapped = actions.onInfoTapped
        // Build every subview here: updateLayout runs on every change and must stay cheap.
    }

    public func updateLayout(in container: UIView, data: WFPWidgetLayoutData) {
        container.isHidden = !TorridCardParts.shouldShow(data)
    }
}
```

- `buildLayout` runs once. Build subviews here.
- `updateLayout` runs on every change (quote arrived, loading, toggle). Set text, state and visibility here; do not rebuild the card structure. The one exception is per-quote content: the cart card re-creates its benefit rows from `displayWidgetText`.
- `WFPWidgetLayoutData` carries `quoteResponse`, `loading`, `toggleIsOn`, `showDisclaimer` (plus `toggleStyle` and the three background colours, which the Torrid layouts ignore).
- `WFPWidgetLayoutActions` carries `onInfoTapped` (opens the SDK info screen), `onToggleChanged(Bool)` (tell the SDK the shopper changed the opt-in) and `onDisabledTapped`.
- `defaultShowDisclaimer` is the value used until the host sets `SeelWFPView.showDisclaimer`.

Inject it on the SDK view:

```swift
let card = SeelWFPView(frame: .zero)
card.backgroundColor = .clear
card.customLayoutProvider = TorridCartCardLayout(theme: theme)
```

Keep one provider instance per view. Setting the same instance again does nothing. While a custom provider is set, a quote with a different `type` does not swap it out. Assigning or clearing the provider resets the container first (visible, alpha 1, the background you set before the first custom provider, no border, the `cornerRadius` value, no gestures from the previous provider), so the Torrid layouts set their own border and fill in `buildLayout` and their visibility in `updateLayout`. "Learn more" opens a pop-out card over a dimmed backdrop (tap outside or the close icon dismisses) in the Torrid design: TORRID wordmark header, covered rows, two tiles, Privacy/Terms and "Powered by Seel". The template sets `customInfoLayoutProvider` to `TorridInfoLayout`. The fixed copy (the TORRID wordmark text, the tiles, the tagline and the icons) lives there; the header title and the covered rows come from the quote, each with a code fallback. It has no opt-in button. Without it the SDK shows its full-screen default; `SeelWFPView.customInfoLayoutProvider` (a `WFPInfoLayoutProvider`) can replace it.

A custom `customInfoLayoutProvider` must present as `.overFullScreen` or `.pageSheet`, not `.fullScreen`: a full-screen modal fires the screen's `viewWillDisappear`, which unbinds the card, so the info screen's opt-in would never reach the holder.

The read-only review card on the checkout screen is not a `SeelWFPView`. The screen builds `TorridCheckoutCardLayout(mode: .readOnly)` into a plain `UIView` and calls `updateLayout` with the public `WFPWidgetLayoutData` init from the holder on every render, so each screen sends one quote request and the two cards cannot disagree. Its "Learn more" opens the checkbox card's info screen.

Both cards show only for a usable quote (`TorridBagState.isUsable`: accepted with a finite price), the same rule the holder's `quotePrice` uses, plus a placeholder while loading. The cart card's spinner runs only while a request is loading.

Accessibility expectations the example meets, and you should keep: every tappable control is at least 44pt (the checkbox is a 44x44 button around a 20pt indicator; "Learn more" has a 44pt minimum height in both cards, and the checkout body label that carries it draws its text from the top); the checkout checkbox is disabled while loading or without a usable quote, because the SDK would answer that tap with a forced false; the checkbox exposes its state through `accessibilityValue` ("checked" / "unchecked"); the text link in the checkout card has a custom accessibility action as well as the tap gesture; "Powered by Seel" stays at 9pt or larger (the checkout card uses a 9pt corner caption as in Figma, the cart card 10pt). The checkbox indicator re-applies its border colour on every state change because `CGColor` does not follow dark mode; if you make card colours dynamic, re-apply the container border in `updateLayout` too.

## 6. Checkout+ and Checkout buttons

`SeelCheckoutPlusView` draws two buttons: Checkout+ (with Seel) above plain Checkout. It never navigates, never changes opt-in and never calls the network. You pass it a state and handle the taps:

```swift
let checkoutPlus = SeelCheckoutPlusView()
checkoutPlus.theme = theme
checkoutPlus.onCheckoutPlus = { [weak self] in self?.choose(optIn: true) }
checkoutPlus.onCheckout = { [weak self] in self?.choose(optIn: false) }

checkoutPlus.state = state.checkoutPlusState
```

`SeelCheckoutPlusState` fields: `subtotal`, `currency`, `quotePrice`, `isLoading`, `productName`, `optedIn`, `isEligible`, `ineligibleReason`. Build it from live values (`TorridBagState.checkoutPlusState`):

```swift
SeelCheckoutPlusState(
    subtotal: subtotal, currency: currency, quotePrice: quotePrice, isLoading: isLoading,
    productName: productName, optedIn: optedIn, isEligible: !isMixedCart,
    ineligibleReason: isMixedCart ? yourEligibilitySentence : nil)
```

What the view shows follows from the state: loading shows a disabled Checkout+ with a spinner; no usable price hides Checkout+ and leaves plain Checkout; `isEligible == false` shows Checkout+ disabled with `ineligibleReason` as its second line (the eligibility rule is yours, so the sentence is host copy); otherwise Checkout+ is enabled.

Button text comes from `theme.checkoutPlusCopy` templates with `{price}`, `{subtotal}`, `{total}` and `{name}` placeholders (see `make()` in `TorridTheme.swift`). The view fills them from the state every time it renders, so totals are computed live in decimal. Never store a finished label.

One source of truth for opt-in. `TorridBagState.optedIn` is the only flag. The SDK card reports changes in, the holder pushes the value back out:

```swift
card.optedIn = { [weak card, weak state] opted, quote in
    guard let state = state else { return }
    if !state.isLoading {
        state.setQuote(quote)
        if let quote = quote, TorridBagState.isUsable(quote) { state.setOptedIn(opted) }
    }
    // The holder may refuse an opt-in (mixed cart), so the card must be told the final value.
    card?.setToggleState(state.optedIn)
    if state.optedIn != opted {
        DispatchQueue.main.async { [weak card, weak state] in
            guard let state = state else { return }
            card?.setToggleState(state.optedIn)
        }
    }
}
```

Why each line is there (`TorridQuoteLoader.bind`):

- The SDK reports `false` that is not the shopper's choice: on a quote error, a rejected or unrecognised quote, and for a tap or info-screen choice while a request is pending. The holder takes the opt-in only from a usable quote and ignores callbacks while it is loading, so the choice survives a failed request and the row comes back on retry.
- The info screen's opt-in sets the SDK toggle after this callback returns, so a refused opt-in is pushed again on the next main-queue turn.
- Each screen binds its card in `viewWillAppear` and calls `TorridQuoteLoader.unbind(card)` in `viewWillDisappear`, so a covered screen's late opt-in callback cannot overwrite a choice made on the screen on top. Unbinding does not cancel the card's request: a cancelled back swipe brings the screen back, and its quote must still reach the holder.
- Loading belongs to a request: `load` calls `state.beginRequest()`, and only that request's `finishRequest` or `cancelRequest` ends it, so a covered screen's late response cannot overwrite a newer request. Only a freed card loses its response (`SeelWFPView` drops it), so the card's deallocation cancels its request; otherwise popping checkout mid-request would leave the bag loading and ignoring every callback. Use `beginRequest` rather than `setLoading(true)` for real requests.
- `TorridQuoteLoader.finish` ignores `.failure(.cancelled)`: the SDK reports a superseded request as cancelled; the newer request's result is the one that fills the holder.

`SeelWFPView` starts with its toggle on, so `TorridQuoteLoader.load` calls `setToggleState` with the holder's value before the first request; otherwise the first quote would opt the shopper in. The host owns navigation: the Checkout+ tap sets opt-in on the holder and then your code pushes the next screen.

## 7. What the server drives and what you own

Seel's quote decides the price, the product name and the copy. The layouts read these fields from `quote.extraInfo` and `quote`:

| Quote field (JSON key) | Swift property | Used for |
|---|---|---|
| `price`, `currency` | `quote.price`, `quote.currency` | The price in the card title and the Checkout+ labels |
| `status` | `quote.status` | Accepted with a price shows the cards; `.rejected`, any unknown status, or a missing price hides them |
| `extra_info.widget_title` | `extraInfo?.widgetTitle` | Product name in the card title and labels, and the info screen header title |
| `extra_info.widget_disclaimer` | `extraInfo?.widgetDisclaimer` | Disclaimer line in the cart card header |
| `extra_info.display_widget_text` | `extraInfo?.displayWidgetText` | Benefit rows in the cart card; each entry is `"Title\nCaption"`, split on the first newline |
| `extra_info.coverage_details_text` | `extraInfo?.coverageDetailsText` | Entry 0 is the checkout card body. Entries from index 1 are the info screen's "What's covered" rows, each `"Title\nCaption"` split on the first newline |

The info screen's covered rows are server-driven from `extra_info.coverage_details_text`, entries from index 1 (entry 0 is the checkout card body and is never repeated there). An entry with no newline, or a blank title or caption, is skipped. When no valid row is left (the field is absent or empty, has one entry, or every entry is malformed) the screen shows the fallback rows in `TorridInfoLayout.swift`. Rows take the icons in that fallback list by position, and rows beyond it use the generic `checkmark.circle` symbol. To change that wording, the coverage rows or figures, ask Seel; it is configured on our side, not in your app.

Convention to follow: entry 0 of `coverage_details_text` is the checkout card body and entries 1 and up are `"Title\nCaption"` rows. The other SDK layouts (default, EBTH) render every entry as a coverage item, and today's real quotes carry short coverage phrases with no newline, so Torrid's server config must follow this convention before server rows show; until then the info screen shows the fallback rows.

The two tiles ("Instant resolution", "24/7 support"), the TORRID wordmark text, the tagline and the icons are code-owned in `TorridInfoLayout.swift`; Seel does not send them. The info screen header title is server-driven: `extra_info.widget_title` plus the price, like the card title (`defaultProductName` when the quote has no title), with "Worry-Free Purchase®" as the code default when there is no quote.

`WFPWidgetLayoutProvider` and `WFPInfoLayoutProvider` are `@MainActor`, so a conforming layout is built and updated on the main thread and may touch UIKit directly. Mark any test case that creates one `@MainActor` too.

You own: colours, fonts, radii, layout, spacing, icons (the example uses SF Symbols tinted with `accent`; on iOS 13 the newer symbols fall back to the cart glyph, so swap in your own assets if that matters), "Learn more" and "Powered by Seel" placement, the eligibility rule, and navigation.

## 8. Do not

- Do not hardcode a price, total or price label. Take the price from the quote and let `SeelCheckoutPlusView` fill `{price}`, `{subtotal}` and `{total}`.
- Do not hardcode policy copy or figures ($6.00, 90 days, the eligibility sentence from the fixture) in the cards. They are placeholder values in `TorridFixtures.swift` and will differ in production. The only policy copy kept in code is the info screen's fallback covered rows, used when the quote carries none. The two tiles, the TORRID wordmark text, the tagline and the UI labels ("What's covered", "Privacy Policy", "Terms of Service", "Learn more", "Powered by Seel") are also in code and are not server-driven.
- Do not keep a second opted-in flag in a view controller or a view. Read and write `TorridBagState.optedIn` only.
- Do not show Checkout+ or the card when the quote is not accepted. The holder returns `quotePrice == nil` for a missing or rejected quote, so a stale opt-in never reaches the total.
- Do not make tap targets smaller than 44pt.
