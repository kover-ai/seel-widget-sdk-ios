# BRIEF for builders: checkout-plus-template

You build ONE ticket from tickets.md against the frozen contract.md (both in this folder, also committed under docs/checkout-plus-template/ on the integration branch). Read the ticket, contract and design first.

Hard rules
- Work only in the worktree and branch the lead gives you. Commit semantically (`feat:`, `test:`, `docs:`), each commit one logical step. Never push, merge, open PRs, touch Linear, or run a dev server.
- No em dashes anywhere (code, comments, docs, commits). Use a hyphen.
- Code comments explain WHY only (a constraint, a platform quirk, a bug avoided). No narration, no "Returns X", no test step comments. Doc comments on new public types: one short line that includes "experimental", plus why if non-obvious.
- Change only what the ticket names. A defect outside it: report it as a Gotcha in your final message.
- Match existing style: iOS Swift 5 UIKit, SnapKit allowed inside the SDK module only (never in Example/SeelWidget/Torrid); Android widget module is Java, widget-compose and example Torrid code are Kotlin.

iOS (kover-ai/seel-widget-sdk-ios)
- There is NO Xcode on this machine: you cannot compile or run tests. Write the code and tests carefully against iOS 13 API. Cheap local check you must run: `xcrun swiftc -parse <each changed .swift file>` (syntax only) and paste its output. The lead compiles and tests on GitHub Actions CI (ci.yml, xcodebuild test on the package, every test target in Package.swift runs).
- Tests live in Tests/SeelWidgetTests (`@testable import SeelWidget`, `@MainActor` classes as in SeelWFPViewQuoteResultTests.swift). New test targets must be added to Package.swift.
- Be precise with Swift access control: anything a host needs is `public`, including inits of public structs (memberwise inits are internal).

Android (kover-ai/seel-widget-sdk-android)
- Build with `export JAVA_HOME=/opt/homebrew/opt/openjdk@17` and `./gradlew ...` from the worktree root (local.properties already points at the SDK). You are the only one running Gradle; run only the tasks your ticket's Done-when names. Never `--parallel`, keep the default heap. Run `./gradlew --stop` when you finish.
- Tests: JUnit + Robolectric 4.11.1 under widget/src/test and widget-compose/src/test (prior art: CallbackThreadTest, TestSupport, SeelWFPWidgetTest).

Finish with: branch, commits (sha + subject), the commands you ran with their real output (pasted, trimmed), anything unverified, your 3 riskiest lines in plain words, and a one-line `Why:` for every non-obvious choice.
