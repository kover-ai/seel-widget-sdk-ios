# design.md: host provider for the Seel mobile widget SDKs

## Modules and seams
| repo | seam (the only place transport is chosen) | views that call it (unchanged) |
|---|---|---|
| android widget | `network/SeelApiClient`: `getQuotes`, `createEvents`, `postUserConfig` | `ui/SeelWFPView.createQuote` (stale gate `latestRequestToken`), `ui/SeelWFPView` opt-out -> `postUserConfig`, `SeelWidgetSDK.createEvents`; widget-compose `SeelWFPWidget` calls `SeelWFPView.setup/updateWidgetWhenChanged`, so it inherits provider mode with no code change |
| ios | `Network/NetworkManager`: `createQuote`, `createEvents`, `postUserConfig` | `UI/SeelWFPView.createQuote` (stale gate `latestRequestToken`), `SeelWidgetSDK.createEvents` |
| react native | `src/utils/http_util.ts`: `createQuote`, `createEvent` | `ui/seel-wfp-widget.tsx fetchNetworkData` (stale gate `requestIdRef`), `utils/event_util.sendOptInEvent` |

Why the client layer: one branch point per SDK, every view and the Compose wrapper get provider mode for free, and the open Checkout+ PRs (Android #30, iOS #31) live in the view and layout layer, so the two compose without touching each other.

## Data flow (provider mode)
view -> client seam -> builds SeelHostRequest(operation, path, JSON body built as in key mode, apiVersion) -> host provider -> host backend adds X-Seel-Api-Key -> Seel -> host returns (status, raw body) -> client seam applies the same status / parse / retry / deadline rules as key mode -> view callback on main -> view stale gate.

## Failure modes
| failure | handling |
|---|---|
| host never answers | SDK deadline per contract s4, then the network error path; late answer ignored |
| host answers twice | per-attempt latch plus call-level terminal latch (contract s4 Exactly once); a duplicate never starts a second retry chain |
| host blocks inside send | Android: documented main-thread, must-not-block contract; a blocking call throws NetworkOnMainThreadException in the host's own code |
| host answers on a background thread | SDK hops to main before touching views or integrator callbacks |
| host returns HTML or junk with 200 | decoding error, as key mode with a junk body |
| host provider throws synchronously inside send | caught, treated as failure (Android catch RuntimeException, RN async wrapper; iOS protocol methods do not throw) |
| integrator configures both modes | last configure wins (native); RN single call with both = provider |

## Secrets handling
Provider mode: the SDK holds no secret. Key mode: unchanged (Android keeps the key in memory only since OP-13661; iOS in memory). RN key-mode `headers:` info log currently prints the key header; it is masked in R1.

## Observability
Debug-only log lines (existing loggers): `provider quote attempt <n>`, `provider quote status <code>`, `provider deadline hit`. Production: none, same as today.

## Downstream calls
| step | callee (repo, file:line on origin/main) | callee's validations | cross-record preconditions | side effects |
|---|---|---|---|---|
| quote | host backend, then Seel POST /v1/ecommerce/quotes (Seel API, not in these repos) | Seel validates body (seen on test: `line_items.image_urls is required`, `customer.customer_id can't be blank`, `merchant not found`) | none added by this work, checked: the SDK body is built by the same code as key mode (iOS: semantically equal, key order not stable) | none new; same quote creation as key mode |
| event | host backend, then Seel POST /v1/ecommerce/events on the log host | unknown (log host not readable here); unchanged body | none added | same event record as key mode |
| user config | host backend, then Seel POST /v1/ecommerce/user-configs/{user_id} | unchanged body | none added | same opt-out record as key mode |

## Rollback line
Key-mode integrators: nothing changes for them (provider code is unreachable unless a provider is configured). Provider-mode integrators: fix or revert their host backend, or pin the previous SDK release. Repo: revert the merge commit on main before any release.

## Test seams
Android: Robolectric + MockWebServer (prior art SeelApiClientRetryTest): provider mode asserts `server.getRequestCount() == 0`; key mode asserts `X-Seel-Api-Key` header present. Stale gate: SeelWFPView with a provider that holds callbacks and answers out of order.
iOS: XCTest (prior art SeelWFPViewQuoteResultTests): a URLProtocol stub counting requests (must stay 0 in provider mode), fake provider for the stale gate.
RN: jest (prior art widget.test.tsx): global fetch mock must not be called in provider mode; key mode fetch called with the key header.
