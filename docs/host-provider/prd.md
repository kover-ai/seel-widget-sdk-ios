# PRD: Server-side host provider for the Seel mobile widget SDKs
Slug: host-provider   Owner: Travis   Status: draft
Lens: customer (integration is pain-free and safe) and business (unblocks mobile integrations whose security review refuses a secret in the app)
Ownership: owned (pod-owned SDK repos: seel-widget-sdk-android, seel-widget-sdk-ios, react-native-seel-widget; no rate, pricing, claims or risk rule changes; Seel API contract unchanged)
Source: Travis, gate 1 grill 2026-12-14, recorded by the main session in its decisions log (the rows are not in this run dir; decisions quoted from the lead brief)

## Problem (the user's view, with evidence)
Every Seel mobile SDK today needs the merchant's Seel API key inside the shipped app:
- Android `SeelClient.configure(context, apiKey, env, baseURL)` throws without a key (widget/src/main/java/com/seel/widget/core/SeelClient.java:60 on origin/main 3bed7b5); the OkHttp interceptor adds `X-Seel-Api-Key` to every call (network/SeelApiClient.java ~line 112).
- iOS `NetworkManager.createDefaultConfiguration` throws without a key and adds `X-Seel-Api-Key` (SeelWidget/Network/NetworkManager.swift on origin/main 2193d71).
- React Native `Request.defaultHeaders` adds `X-Seel-API-Key` (src/network/request.ts on origin/main 5c6baec).
A key in an app binary can be extracted by anyone who downloads the app. It authorises quote and event calls for that merchant. Per Travis at the grill (unverified by this lane, no link in the brief): a pending mobile integration will not ship a Seel key in its app.

## Solution (the user's view)
The host app plugs in its own backend. The SDK hands every Seel call (quote, opt-in event, opt-out user config) to a host-supplied provider object. The host backend adds the Seel key, forwards the body to Seel and returns Seel's status and JSON unchanged. The SDK keeps all its own behaviour (refresh on cart change, retry where the SDK has it today, stale-quote drop, parsing, UI). The key-in-app mode keeps working but is deprecated.

## Value case
- Expected value: no dollar figure sourced. It is a precondition for mobile integrations that refuse a client-side secret; no ARR figure was given at the grill. Priority capped Low by the profile rule; Travis may raise it.
- Commitment: verbal 0.4, an estimate (per Travis, one pending mobile integration needs it). Weighted value: not computable without a figure.
- Effort: estimate, 9 slices across 3 repos.
- Metric: integrators running provider mode. Baseline 0 (it does not exist). Target: first integrator in provider mode on test by 2027-01-31. Measured by: self-report from the integrator, asked by Travis (Seel cannot tell a forwarded server call from an app call in its logs today: Android key mode sends the OkHttp default user agent). SDK correctness proxy: zero requests carrying X-Seel-Api-Key from the SDK in provider mode, proved by each SDK's unit tests.
- Kill criteria: if no integrator self-reports provider mode by 2027-03-31 (Travis asks), stop investing beyond this release (keep the code, it costs nothing to carry).
- Needed-by: before the next mobile integration's security review; no hard date given.

## User stories
1. As a merchant's mobile engineer, I want to give the SDK a provider that calls my backend, so that my app never holds the Seel API key.
2. As a merchant's backend engineer, I want a short spec of what to forward, so that my endpoint is a thin, safe passthrough.
3. As an existing integrator on the key mode (EBTH on iOS), I want my app to keep working on upgrade, so that nothing breaks; I only see a deprecation warning.
4. As a shopper, I want the widget to behave exactly as before (refresh, stale responses dropped, opt-in events), so that checkout is unchanged.

## Decisions (gate 1, Travis 2026-12-14)
1. Quote provider: the host implements fetchQuote against its own backend. The SDK keeps refresh-on-cart-change, retry and stale-quote logic and swaps only the transport. Generic, no merchant-specific code.
2. Key mode deprecated, not removed. configure(apiKey) keeps working, is marked deprecated, docs say server-side only. Removal in a later major.
3. Events, and every other Seel call the SDK makes (Android and iOS user-configs), go through the host provider too.
Interface shape (default, not yet a human decision, read at gate 5): one provider object per app with one `send` method for every Seel call; the request carries the operation (quote, event, user config), the Seel path, the JSON body built as in key mode and the API version; the host answers with Seel's HTTP status and raw body, or a transport failure. Chosen over one method per call (the brief's fetchQuote wording) so a host writes one forwarder and a future Seel call is not a breaking change.

## Testing decisions
Highest seam is the SDK's client layer (Android SeelApiClient, iOS NetworkManager, RN http_util): a fake provider records each request; tests assert no request carries X-Seel-Api-Key and no network socket is opened in provider mode, the key path still sends the key, and the views' stale-quote gate still drops an out-of-order provider response. Prior art: Android SeelApiClientRetryTest (MockWebServer + Robolectric), iOS SeelWFPViewQuoteResultTests, RN widget.test.tsx (jest).

## Rollout
SDK repos have only main (release branch = prod). Per repo: integration branch pushed, Travis reads it (gate 5), then a PR to main with reviewers. No version bump, publish, tag or pod push in this run. Rollback line: key-mode integrators are untouched (the provider path runs only when a provider is configured); provider-mode integrators fix or revert their host backend or pin the previous SDK release; the repo reverts the merge commit on main before any release.

## Out of scope
- Any merchant-specific backend passthrough endpoint (Deferred: the SFCC cartridge passthrough lives in its own repo and project).
- Removing key mode (later major).
- Releasing or publishing the SDKs.
- Changing the Seel API or the log host.

## Open questions
- Not blocking: does log.seel.com accept events without a key? Under decision 3 the SDK never calls it in provider mode, so the answer does not change the build. Owner: whoever writes the first host backend.

## Handoff (for the spec)
Modules: provider-contract | the provider interface, request and response types, configure overload | none
         client-routing | send quote, event, user-config through the provider when configured | provider-contract
         docs-example | README server-side section + example app fake provider | client-routing
Repos touched: seel-widget-sdk-android | main | y ; seel-widget-sdk-ios | main | y ; react-native-seel-widget | main | y
Contract changes: new public SDK API (provider interface + configure overload + deprecation); no Seel API, webhook, DB or config change
Ops prerequisites: none
Verification: per SDK unit suite green with the provider tests; example app compiles with a fake provider

Plan review: FIX applied round 2, reviewer sonnet (tStack:reviewer deep), 2026-12-14
