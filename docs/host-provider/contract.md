# contract.md: host provider for the Seel mobile widget SDKs

Frozen interface shared by seel-widget-sdk-android, seel-widget-sdk-ios and react-native-seel-widget. Changes only by agreement (gate 3). The Seel HTTP API itself does not change.

## 1. Seel calls the SDKs make today (origin/main, 2026-12-14)

| SDK | call | method + path | host today | retry today | timeout today |
|---|---|---|---|---|---|
| Android | quote | POST /v1/ecommerce/quotes | api(-test).seel.com | 3 attempts, 250 ms base backoff + jitter, network failure or 5xx only, 4xx final | 10 s whole call |
| Android | opt-in event | POST /v1/ecommerce/events | log(-test).seel.com | no app-level retry (OkHttp connection recovery on) | 5 s connect/read/write |
| Android | opt-out user config | POST /v1/ecommerce/user-configs/{user_id} | api(-test).seel.com | same as quote | 10 s whole call |
| iOS | quote | POST /v1/ecommerce/quotes | api(-test).seel.com | none | 5 s |
| iOS | opt-in event | POST /v1/ecommerce/events | log(-test).seel.com | none | 30 s |
| iOS | opt-out user config | POST /v1/ecommerce/user-configs/{user_id} | api(-test).seel.com | none | 30 s |
| RN | quote | POST /v1/ecommerce/quotes | api(-test).seel.com | none | 5000 ms in practice (request.ts reads requestTimeout once at import, before configure) |
| RN | opt-in event | POST /v1/ecommerce/events | log(-test).seel.com | none | 5000 ms in practice (same) |

No other network call exists in the three SDKs (the info page web views load public seel.com pages with no key). Each slice ticket re-greps its repo for any other HTTP call before merging.

## 2. Provider types (same shape in all three SDKs)

A provider is one object per app with ONE method, `send`. Every Seel call the SDK makes goes through it; the request says which call it is. One method means a host writes one forwarder, and a future Seel call is not a breaking interface change. (Shape is a default, not yet a human decision: read at gate 5. The alternative was one method per call, fetchQuote / sendEvent / sendUserConfig.)

### 2.1 Request the SDK hands the host: SeelHostRequest
| field | type | value |
|---|---|---|
| operation | Android `enum SeelHostOperation { QUOTE, EVENT, USER_CONFIG }`; iOS `struct SeelHostOperation: RawRepresentable, Hashable, Sendable` with `static let quote, event, userConfig` (raw values "quote", "event", "user_config"; a struct so adding a call later does not break exhaustive switches); RN string union `'quote' \| 'event' \| 'user_config'` | which Seel call this is; lets the host route quotes and events to different Seel hosts |
| path | string | the Seel path with no host, leading slash, path params filled: `/v1/ecommerce/quotes`, `/v1/ecommerce/events`, `/v1/ecommerce/user-configs/<encoded user_id>`. user_id encoding (Android and iOS): RFC 3986 unreserved characters kept, everything else percent-encoded, so `user/1 a?b#c` becomes `user%2F1%20a%3Fb%23c` |
| body | string (Android, RN), Data (iOS) | the JSON the SDK builds in key mode, built by the same code path: Android `new Gson().toJson(request)` (what GsonConverterFactory.create() sends), iOS `toDictionary()` + `JSONSerialization.data(withJSONObject:)` (key order not stable, so equality is semantic, never byte for byte), RN `JSON.stringify(request)` |
| apiVersion | string | the value the SDK sends as `X-Seel-Api-Version` in key mode (Android `Constants.VERSION`, iOS `Constants.version`, RN `SeelWidgetSDK.shared.apiVersion`) |

### 2.2 What the host answers
- Seel answered: its HTTP status code and raw response body, unchanged. Android `SeelHostCallback.onResponse(int statusCode, @Nullable String body)`; iOS `.success(SeelHostResponse(statusCode: Int, body: Data))`; RN resolve `{ status: number, body: string | object }` (an object is taken as already-parsed JSON).
- The host could not reach its backend or Seel: Android `onFailure(@Nullable Throwable)`; iOS `.failure(Error)`; RN reject.

### 2.3 Provider interface
- Android, package `com.seel.widget.network`:
  - `public interface SeelHostProvider { void send(@NonNull SeelHostRequest request, @NonNull SeelHostCallback callback); }` Javadoc: called on the main thread, must return at once and answer asynchronously (a blocking network call there throws NetworkOnMainThreadException); may answer on any thread.
  - `public final class SeelHostRequest` with `getOperation()`, `getPath()`, `getBody()`, `getApiVersion()`; public constructor `(SeelHostOperation, String path, String body, String apiVersion)` so hosts can unit test their provider.
  - `public interface SeelHostCallback { void onResponse(int statusCode, @Nullable String body); void onFailure(@Nullable Throwable error); }`
- iOS, all provider types in ONE file `SeelWidget/Network/SeelHostProvider.swift` that imports only Foundation (so it can be typechecked alone with `swiftc -swift-version 6`):
  - `@MainActor public protocol SeelHostProvider: AnyObject { func send(_ request: SeelHostRequest, completion: @escaping @Sendable (Result<SeelHostResponse, Error>) -> Void) }`. Main-actor isolated because SeelWidgetSDK and NetworkManager are @MainActor: a @MainActor host class conforms, and so does a non-isolated class (proved by the I1 swiftc check). Called on the main actor; may complete on any thread.
  - `public struct SeelHostRequest: Sendable { public let operation: SeelHostOperation; public let path: String; public let body: Data; public let apiVersion: String }` with a public memberwise init.
  - `public struct SeelHostResponse: Sendable { public let statusCode: Int; public let body: Data; public init(statusCode: Int, body: Data) }`
- RN (`src/core/SeelHostProvider.ts`, exported from the package root):
  - `export type SeelHostOperation = 'quote' | 'event' | 'user_config'` (RN only sends quote and event today)
  - `export interface SeelHostRequest { operation: SeelHostOperation; path: string; body: string; apiVersion: string }`
  - `export interface SeelHostResponse { status: number; body: string | object }`
  - `export interface SeelHostProvider { send(request: SeelHostRequest): Promise<SeelHostResponse> }`

## 3. Configure
| SDK | provider mode (new) | key mode (deprecated, unchanged behaviour) |
|---|---|---|
| Android | `SeelWidgetSDK.getInstance().configure(Context, SeelHostProvider, @Nullable SeelEnvironment)` and `configure(Context, SeelHostProvider)`; `SeelClient.getInstance().configure(Context, SeelHostProvider, @Nullable SeelEnvironment)` | every `configure(..., String apiKey, ...)` overload on SeelWidgetSDK and SeelClient: `@Deprecated` + Javadoc `@deprecated` pointing to the provider overload |
| iOS | `SeelWidgetSDK.shared.configure(provider: SeelHostProvider, environment: SeelEnvironment = .production)` | `configure(apiKey:environment:)`: `@available(*, deprecated, message: "Ship the Seel API key on your server: use configure(provider:environment:)")`; its doc comment loses the stale baseURL parameter line |
| RN | `SeelWidgetSDK.shared.configure({ provider, environment?, apiVersion?, requestTimeout?, optOutExpiredTime? })` | `apiKey` prop: now optional, JSDoc `@deprecated` |

Rules, all SDKs:
- Last configure wins. Provider configure clears any stored key; key configure clears any stored provider. RN: one configure call holding both uses the provider and does not store the key (dev-only warning log).
- `isConfigured` is true when a provider is set or a non-empty key is set (Android also needs the context, as today).
- `environment` still drives debug logging and, in key mode only, the Seel host. In provider mode the host backend picks the Seel environment.
- Android `getApiKey()` and iOS / RN `apiKey` getters stay (null or empty in provider mode).
- Android `SeelClient.reset()` clears the provider too.
- The provider is read once per SDK call (snapshot); a reconfigure mid-call does not switch providers for that call's retries.

## 4. Behaviour in provider mode (the SDK side)
Principle: provider mode maps every outcome to exactly what key mode produces for the same Seel answer today, except where key mode can crash (noted).

| rule | Android | iOS | RN |
|---|---|---|---|
| No socket to any Seel host, no `X-Seel-Api-Key` anywhere | yes | yes | yes |
| 2xx, body parses to an object | the existing success path (Gson / JSONDecoder / JSON.parse) | same | same |
| 2xx, body literal `null` (Gson yields null) | `SERVER_ERROR` `Server error: <code>` (key mode: Retrofit body() null gives this). Never onSuccess(null), which would crash SeelWFPView on main. Empty or whitespace body: `NETWORK_ERROR`, as the key-mode converter EOF | `.decodingError` (key mode: empty Data goes to the decoder) | throw `POST request failed: <JSON.parse message>` (key mode: response.json() rejects inside post) |
| 2xx, body not JSON or wrong shape | `NETWORK_ERROR` `Network request failed` (key mode: the converter exception goes to onFailure) | `.decodingError` | throw `POST request failed: <parse message>` |
| status outside 2xx | `SERVER_ERROR` `Server error: <code>`; body logged debug only | `.serverError(code)` | throw `POST request failed: HTTP error! status: <code>` plus ` - <body>` when the body is non-empty (key mode string) |
| onFailure / failure / reject | `NETWORK_ERROR` `Network request failed` | `.networkError(error)` | throw `POST request failed: <message>` |
| provider throws synchronously inside send | caught (RuntimeException), treated as onFailure | n/a (send does not throw) | caught (sync throw or rejected promise), treated as reject |
| Retry | QUOTE and USER_CONFIG: RetryInterceptor policy (max 3 attempts, delay `250 ms << (n-1)` + random jitter below 250 ms, retry on failure, per-attempt timeout or status >= 500; 4xx and 2xx final). EVENT: none. Retries scheduled on the main Handler, never sleeping a thread | none (matches today) | none (matches today) |
| Per-attempt timeout | 5 s (key mode READ_TIMEOUT), counts as a failure and is retried | n/a | n/a |
| Whole-call deadline | 10 s incl. retries (key mode CALL_TIMEOUT), all three operations; then `NETWORK_ERROR` | QUOTE 5 s, EVENT and USER_CONFIG 30 s (key mode timeouts); then `.networkError` carrying a timeout error | `SeelWidgetSDK.shared.requestTimeout` read at call time; then throw `POST request failed: Request timeout after <n>ms`. R1 also makes key mode read it at call time (today it is frozen at module import to 5000, so configure({ requestTimeout }) is ignored); the race timer is cleared on settle |
| Exactly once | each attempt is its own object with its own AtomicBoolean; the call has a terminal AtomicBoolean checked before delivery; on settle the deadline and any pending retry Runnable are removed. A duplicate or late answer for any attempt is ignored and never starts a second retry chain | completion hops to the main actor first, then a main-actor flag guards delivery; the deadline work item is cancelled on settle | Promise.race settles once; late answers ignored |
| Thread the SDK calls the provider on | main | main actor | JS thread |
| Callback thread to the integrator | main, whatever thread the host answered on | main actor, as today | n/a |
| Event id | still set by the SDK before the body is built, incl. the direct `SeelApiClient.createEvents` fallback | same | same |
| Stale-quote gate | unchanged in the views. Android: a superseded answer does not update the view but is still passed to the integrator callback (as key mode, SeelWFPView.java:306-310). iOS: superseded answer gives the integrator `.failure(.cancelled)` (as key mode) | same | superseded answer ignored by the widget (as key mode) |
| Logging | bodies only through the existing debug-only loggers | same | same; the key-mode `headers:` info log masks the key to its last 4 characters |

## 5. What the host backend must do (README text source)
1. Accept the SDK's request (operation, path, body, apiVersion) from the app over the host's own authenticated channel.
2. Allow only these paths, checked against the operation: `/v1/ecommerce/quotes`, `/v1/ecommerce/events`, `/v1/ecommerce/user-configs/{user_id}`. Never act as an open proxy.
3. POST the body unchanged to the Seel host for the environment: quotes and user configs to `https://api.seel.com` (test: `https://api-test.seel.com`), events to `https://log.seel.com` (test: `https://log-test.seel.com`), with headers `Content-Type: application/json`, `Accept: application/json`, `X-Seel-Api-Key: <key from server secrets>`, `X-Seel-Api-Version: <apiVersion from the request>`.
4. Return Seel's HTTP status and JSON body unchanged.

## 6. External fields

The SDK reads no new field. In provider mode the quote response body reaches the same parser unchanged, so every field the widget reads (status, price, currency, is_default_on, extra_info) keeps its key-mode meaning.

| field | source system | entry path | meaning | prod sample (query, log id or request id + the value seen) |
|---|---|---|---|---|
| HTTP status code | Seel quote API (/v1/ecommerce/quotes), relayed by the host backend | SDK quote via host provider | 2xx = parse body; else SERVER_ERROR / .serverError / throw, same as key mode | test env, Seel trace_id 0a018c67179728017430509241 (2026-12-14): 400 |
| response body (error case) | Seel quote API (/v1/ecommerce/quotes), relayed by the host backend | SDK quote via host provider | Seel JSON passed unchanged; the SDK logs it in debug only | test env, Seel trace_id 0a018c67179728017430509241: {"error":"merchant not found"} (the example test merchant is missing on test, known as WFL-695) |
| `price`, `status`, `currency`, `is_default_on` | Seel quote API (/v1/ecommerce/quotes), relayed by the host backend | SDK quote via host provider | unchanged key-mode meaning; same parser, same bytes | no accepted test quote obtainable in this run (WFL-695); value seen in key mode on test: trace_id 0a018c67179728015738992331 returned 400 before pricing, so the parser input for these fields is identical by construction (body unchanged) |
