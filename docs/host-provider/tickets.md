# Ticket graph (slug host-provider)

Integration branch per repo: `feature/<repo parent key>-host-provider`, cut from origin/main. Its first commit holds this spec under `docs/host-provider/` (prd.md, design.md, contract.md, tickets.md); the last commit before the gate 5 read deletes that folder. Sub-branches per ticket off the integration branch. Android and RN slices merge into the integration branch locally after a reviewer PASS and a green local suite. iOS has no local Xcode (CLI tools only), so each iOS slice opens a draft PR into the iOS integration branch (never main) to run CI, and merges on green CI plus PASS. No PR to main until Travis's go (gate 5).

Shared: every criterion is checked against contract.md; "as key mode" means the exact outcome contract s4 lists.

## Overlap rule (all slices)
Open Checkout+ PRs touch: Android #30 README.md, CHANGELOG.md, example/build.gradle, example AndroidManifest, example MainActivity.java, widget ui/SeelWFPView.java, ui/SeelWFPInfoActivity.java, widget-compose SeelWFPWidget.kt and SeelWFPWidgetTest.kt (Android slices must not edit those four widget files; new tests go in new test files); iOS #31 Package.swift, README.md, Example ViewController.swift, project.pbxproj, SeelWidget/UI/SeelWFPView.swift, SeelWFPInfoViewController.swift, WFP layout providers, Tests/SeelWidgetPublicAPITests. Slices must not edit iOS SeelWFPView.swift, Package.swift, ViewController.swift or project.pbxproj (new test files under Tests/SeelWidgetTests are picked up by SwiftPM), and keep README/CHANGELOG/MainActivity edits to one appended section or the fewest lines possible. RN has no open Checkout+ PR.

## Android ([Repo] seel-widget-sdk-android)

### A1 [FE] Android SDK: configure with a host provider and deprecate the API key configure
Branch `feature/<A1>-host-provider-configure`. Behaviour: an integrator can configure the SDK with a SeelHostProvider; key configure keeps working but is deprecated. No transport change yet.
Criteria:
1. The public types in contract s2.3 exist with the exact signatures (SeelHostProvider.send, SeelHostRequest getters + public constructor, SeelHostCallback, SeelHostOperation QUOTE/EVENT/USER_CONFIG).
2. Given `SeelWidgetSDK.configure(ctx, provider, DEVELOPMENT)`, then isConfigured() is true, getApiKey() is null, SeelClient.getHostProvider() returns the provider.
3. Given key configure then provider configure, then getApiKey() is null. Given provider configure then key configure, then getHostProvider() is null and getApiKey() is the key. Given reset(), both are null and isConfigured() is false.
4. Given `configure(ctx, (SeelHostProvider) null)`, configure throws IllegalArgumentException (as a null key does today). A bare literal null second argument is now ambiguous for Java callers; the CHANGELOG says so.
5. Every key configure overload on SeelClient and SeelWidgetSDK has @Deprecated (asserted by reflection: `Method.isAnnotationPresent(Deprecated.class)` on each overload; fails if any lacks it).
6. Key-mode regression: after key configure, a quote reaches MockWebServer with header X-Seel-Api-Key equal to the key.
Contract: s2.3, s3. Done when: `./gradlew :widget:testDebugUnitTest` green with the new test class. Blocked by: none. Level deep. Model sonnet.
Test plan: criteria 2 to 6 are Robolectric tests at SeelClient / SeelWidgetSDK (6 at SeelApiClient with MockWebServer, prior art SeelApiClientRetryTest); 1 is covered by the tests compiling against the public signatures. Live check: none (WFL-695, no test merchant). Fails without the feature: criterion 2 does not compile; criterion 5 fails on any un-annotated overload.

### A2 [FE] Android SDK: get quotes through the host provider with the SDK's retry, timeout and exactly-once rules
Branch `feature/<A2>-host-provider-quotes`. Behaviour: in provider mode the widget's quote goes to the provider and nothing leaves the device for a Seel host.
Criteria (all at SeelApiClient.getQuotes unless named):
1. Provider mode: send receives operation QUOTE, path `/v1/ecommerce/quotes`, body equal to `new Gson().toJson(request)`, apiVersion `Constants.VERSION`; MockWebServer request count stays 0; send is invoked on the main looper.
2. 200 + valid quote JSON: onSuccess with the parsed QuotesResponse on the main thread, also when the provider answers from a background thread.
3. 200 + `null`: onError SERVER_ERROR `Server error: 200`, onSuccess never called. 200 + empty body: NETWORK_ERROR. 200 + `not json`: NETWORK_ERROR.
4. 503, 503, 200: onSuccess after exactly 3 send calls. 400: SERVER_ERROR after exactly 1 call. onFailure x3: NETWORK_ERROR after 3 calls. Provider throws RuntimeException: treated as onFailure (retried, then NETWORK_ERROR).
5. Attempt 1 answers onResponse(503) twice: total send calls at most 3 and exactly one delivery. A late answer for attempt 1 arriving after attempt 2 started is ignored.
6. Provider never answers: attempts time out at 5 s each and are retried; NETWORK_ERROR delivered at the 10 s deadline (Robolectric paused looper / ShadowSystemClock); a later answer does not call back again.
7. Provider swapped by a configure mid-retry: remaining attempts of that call still go to the original provider.
8. Stale gate (SeelWFPView seam): the provider holds two requests and answers request 2 then request 1; the view shows request 2's quote; request 1's answer still reaches the integrator callback (as key mode) but does not change the view.
Contract: s2, s4. Done when: `./gradlew :widget:testDebugUnitTest` green. Blocked by: A1. Level deep. Model opus (concurrency: retry, deadline, exactly-once).
Test plan: one Robolectric test per criterion, automated; fake provider records calls and threads. Live check: none (WFL-695). Fails without the feature: criterion 1 (send call count 1, server count 0) and criterion 5 (send count 4+ under a per-call latch).

### A3 [FE] Android SDK: send opt-in events and opt-out user configs through the host provider
Branch `feature/<A3>-host-provider-events`.
Criteria:
1. Provider mode, SeelWidgetSDK.createEvents: send gets operation EVENT, path `/v1/ecommerce/events`, body with a non-empty event_id; MockWebServer count 0. Direct `SeelApiClient.createEvents` with no event id: the body still carries a generated event_id.
2. Event 200 + EventsResponse JSON: onSuccess. Event 500: SERVER_ERROR after exactly 1 send (events never retry). Event never answered: NETWORK_ERROR at 10 s.
3. Provider mode, postUserConfig("user/1 a?b#c", req): send gets operation USER_CONFIG, path `/v1/ecommerce/user-configs/user%2F1%20a%3Fb%23c`, body equal to Gson of the UserConfigRequest; 503 then 200 gives 2 send calls; MockWebServer count 0.
4. Key-mode regression: an event reaches the log base URL (reinitialize(logBaseUrl) seam) with the key header.
5. createEvents and postUserConfig called from a background thread: send is invoked on the main looper (test records Looper.myLooper() == Looper.getMainLooper()) and the callback arrives on main.
6. Documented grep on the ticket: `git grep -n -E "import (retrofit2|okhttp3)|HttpURLConnection|openConnection|java\.net\.URL;" widget/src/main widget-compose/src/main` hits only SeelApiClient.java, SeelApiService.java and RetryInterceptor.java (SeelWebViewController public-page loads are the known exception).
Contract: s2, s4. Done when: `./gradlew :widget:testDebugUnitTest :widget-compose:testDebugUnitTest` green. Blocked by: A2. Level deep. Model sonnet.
Test plan: Robolectric tests for 1 to 5, automated; 6 is a recorded command output. Fails without the feature: MockWebServer receives the event or user config.

### A4 [Docs] Android SDK: README server-side provider section and an example app fake provider
Branch `feature/<A4>-host-provider-docs`.
Criteria:
1. README gains one appended "Server-side provider (recommended)" section: Java and Compose usage, the main-thread must-not-block rule, the host backend steps from contract s5 (allowed paths per operation, Seel hosts per env, both headers, return Seel's status and JSON unchanged), and the key configure marked deprecated, server-side only. No literal API key in the new section.
2. The example app gets a new FakeHostProvider file that answers QUOTE with a canned accepted quote and EVENT / USER_CONFIG with 200 `{}`; MainActivity uses it by default via one constant, with key mode kept behind that constant (the existing test-env key literal stays where it is, not copied).
3. CHANGELOG Unreleased entry. No version bump.
Done when: `./gradlew :example:compileDebugJavaWithJavac` (compile only, no install, no assemble of a release) green, and `grep -n "X-Seel-Api-Key" README.md` hits only inside the backend steps. Blocked by: A3. Level standard. Model sonnet.
Test plan: compile check + grep, both recorded; fails if the example does not compile against the A1 API.

## iOS ([Repo] seel-widget-sdk-ios)

### I1 [FE] iOS SDK: configure with a host provider, get quotes through it, deprecate the API key configure
Branch `feature/<I1>-host-provider-quotes`.
Criteria:
1. `SeelWidget/Network/SeelHostProvider.swift` holds the contract s2.3 types and imports only Foundation. Check: `swiftc -swift-version 6 -typecheck SeelWidget/Network/SeelHostProvider.swift Tests/Swift6Conformance/Conformers.swift` exits 0, where Conformers.swift (a new file, not in any SwiftPM target) declares one `@MainActor final class` conformer and one plain `final class` conformer.
2. `configure(provider:environment:)`: isConfigured true, apiKey nil. configure(provider:) after configure(apiKey:) clears the key; configure(apiKey:) after configure(provider:) clears the provider.
3. Provider mode createQuote: send gets operation .quote, path `/v1/ecommerce/quotes`, a body that JSON-decodes to the same object as `toDictionary()` of the request (semantic equality), apiVersion `Constants.version`; a URLProtocol stub registered on the session the SDK uses records 0 requests (positive control: the key-mode test through the same stub records 1 with X-Seel-Api-Key).
4. 200 + valid JSON: .success on main, also when completion runs on a background queue. 200 + empty Data: .decodingError. 200 + junk: .decodingError. 500: .serverError(500). failure: .networkError. No retry: exactly 1 send per createQuote.
5. Completion called twice: one delivery. Never called: .networkError at 5 s (injectable timeout for the test), later answer ignored.
6. Stale gate through SeelWFPView.createQuote (no edit to SeelWFPView.swift): two calls, the first answered last: the first's completion gets .failure(.cancelled) as key mode, the view applies the second.
7. configure(apiKey:) carries `@available(*, deprecated` (documented grep `grep -n "@available(\*, deprecated" SeelWidget/Core/SeelWidgetSDK.swift`), and the stale baseURL doc line is gone.
Contract: s2, s3, s4. Done when: draft PR into the iOS integration branch shows CI "Build and test" green, plus the swiftc check output. Blocked by: none. Level deep. Model sonnet.
Test plan: XCTest for 2 to 6 at NetworkManager / SeelWidgetSDK / SeelWFPView seams (prior art SeelWFPViewQuoteResultTests), automated in CI; 1 and 7 recorded commands. Fails without the feature: send count 0 and stub count 1 in provider mode.

### I2 [FE] iOS SDK: send opt-in events and opt-out user configs through the host provider
Branch `feature/<I2>-host-provider-events`.
Criteria:
1. createEvents in provider mode: operation .event, path `/v1/ecommerce/events`, body with a non-empty event_id, stub count 0; 200 + EventsResponse JSON -> .success; 500 -> .serverError(500) after 1 send; never answered -> .networkError at 30 s (injectable).
2. postUserConfig(merchantID:, userID: "user/1 a?b#c", optedOut: true): operation .userConfig, path `/v1/ecommerce/user-configs/user%2F1%20a%3Fb%23c`, body semantically equal to UserConfigRequest; stub count 0.
3. Key-mode regression for events through the stub: carries X-Seel-Api-Key.
4. Documented grep: `git grep -n -E "URLSession|dataTask" SeelWidget` hits only Network/Request.swift.
Done when: draft PR CI green. Blocked by: I1. Level deep. Model sonnet.
Test plan: XCTest for 1 to 3 in CI; 4 recorded. Fails without the feature: stub records the event.

### I3 [Docs] iOS SDK: README server-side provider section and an example app fake provider
Branch `feature/<I3>-host-provider-docs`.
Criteria: README appended section as A4.1 (Swift snippet for a @MainActor host, main-actor call rule); Example gets a new FakeHostProvider.swift used from AppDelegate by default behind one constant, key mode kept; no edit to ViewController.swift or project.pbxproj. If adding the file to the Example target needs a pbxproj edit, the fake provider snippet lives in the README and AppDelegate only, and the ticket says so.
Done when: CI green on the draft PR (CI builds the package, not the Example; the Example build is unverified on this laptop with no Xcode and no CocoaPods, stated in the report for Travis to accept). Blocked by: I2. Level standard. Model sonnet.
Test plan: CI + README grep for X-Seel-Api-Key only in backend steps.

## React Native ([Repo] react-native-seel-widget)

### R1 [FE] React Native SDK: send quotes and events through a host provider and deprecate apiKey
Branch `feature/<R1>-host-provider`.
Criteria:
1. Types from contract s2.3 exported from the package root.
2. configure({ provider }): isConfigured true, apiKey ''. configure({ provider, apiKey }): provider used, apiKey '' (dev warning). configure({ apiKey }) after a provider: provider cleared.
3. Provider mode createQuote: send gets { operation: 'quote', path: '/v1/ecommerce/quotes', body: JSON.stringify(request), apiVersion }; global fetch mock never called. {status: 200, body: string} and {status: 200, body: object} both resolve the parsed quote. status 500 with body 'boom' rejects `POST request failed: HTTP error! status: 500 - boom`. 200 + 'not json' rejects with prefix `POST request failed: `. send throws synchronously: rejects with that prefix.
4. configure({ provider, requestTimeout: 1234 }) and a never-settling send: rejects `POST request failed: Request timeout after 1234ms` (jest fake timers); key mode with requestTimeout 1234 also times out at 1234; the race timer is cleared after a settled call (no open handle).
5. createEvent in provider mode: { operation: 'event', path: '/v1/ecommerce/events' }, fetch not called.
6. Key-mode regression: fetch called with header X-Seel-API-Key; the `headers:` log shows the key masked to its last 4 characters.
7. Widget stale gate (widget.test.tsx seam): two quotes through the provider, the first answered last: only the second renders.
Done when: `yarn test`, `yarn typecheck`, `yarn lint` green. Blocked by: none. Level deep. Model sonnet.
Test plan: jest tests per criterion, automated (prior art src/__tests__/widget.test.tsx); fails without the feature: fetch mock called in provider mode.

### R2 [Docs] React Native SDK: README server-side provider section and an example app fake provider
Branch `feature/<R2>-host-provider-docs`.
Criteria: README appended section as A4.1 (TS snippet); example App.tsx configures a new fakeHostProvider by default behind one constant, key mode kept (the test-env key literal stays, not copied); CHANGELOG Unreleased entry; no version bump.
Done when: `yarn typecheck` (root tsconfig includes example/src) and `yarn lint` green. Blocked by: R1. Level standard. Model sonnet.
Test plan: typecheck + lint + README grep, recorded.

## Verify
### V1 [Verify] Host provider: all three SDK suites green, overlap report, branches pushed for the gate 5 read
Done when: Android `./gradlew :widget:testDebugUnitTest :widget-compose:testDebugUnitTest`, RN `yarn test && yarn typecheck && yarn lint` green on each integration head; iOS CI green on the last slice PR; `git merge-tree --write-tree` output recorded for Android integration head vs PR #30 head and iOS integration head vs PR #31 head (RN: no open PR); `docs/host-provider/` deleted in the last commit of each integration branch; final review verdict recorded; integration branches pushed. Blocked by A4, I3, R2.
