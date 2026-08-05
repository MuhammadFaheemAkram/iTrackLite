# Phase 1 — SDK Foundation

## Phase Goal

Stand up the skeleton of an iOS analytics SDK the *right* way before any behavior exists: a reusable **local Swift Package** (`TrackLite`) with a small, well-shaped **public API**, integrated by a separate **SampleApp** target that will double as a debugging surface. This phase solves the "empty canvas" problem — it fixes the module boundaries, the public types, the concurrency model, and the app↔package wiring so every later phase slots cleanly behind an API that never has to change.

## What Was Implemented

- A **local Swift Package** at `Packages/TrackLite` (`swift-tools-version: 6.0`, iOS 17 / macOS 14, Swift 6 language mode).
- The **public API surface**:
  - `TrackLite` — the facade (enum namespace) with `initialize`, `shutdown`, `setUserId`, `clearUser`, `track`, `flush`.
  - `TrackLiteConfig`, `TrackLiteEvent`, `EventStatus` — the public value types.
- An internal `TrackLiteLog` wrapper around `os.Logger`, active only in `debugMode`.
- A thread-safe Phase 1 facade backed by `OSAllocatedUnfairLock` (a stand-in for the actor-based manager coming in Phase 2), so the public API is callable and `Sendable`-clean under strict concurrency — methods are stubs that validate input and log.
- The **SampleApp** target: initializes the SDK at launch and renders a placeholder **debug dashboard** (`DebugDashboardView` + `@Observable DashboardModel`) with stat tiles, user identity controls, and demo event buttons wired to the public API.
- First `README.md` and this summary.
- Config changes: renamed the app target/module `TrackLite → SampleApp`, set the bundle id to `BitFuse.SampleApp`, lowered the deployment target to iOS 17.0, and added the local package as a product dependency of the app.

## SDK Concepts Demonstrated

- **API-first design** — shape and freeze the public surface before writing behavior, so internals can churn without breaking consumers.
- **Public vs. internal boundary** — only three types and one facade are `public`; logging and (later) queue/upload internals stay `internal`.
- **Module naming to avoid collisions** — the host app is module `SampleApp` precisely so `import TrackLite` is unambiguous.
- **Value types across the boundary** — `TrackLiteConfig`/`TrackLiteEvent` are `Sendable` structs, ready to cross into an actor.

## iOS / Swift Concepts Demonstrated

- **Swift Package Manager** local package with a library product and a test target.
- **Swift 6 strict concurrency** — `Sendable` conformances and lock-guarded shared state (`OSAllocatedUnfairLock`) instead of unsynchronized `static var`.
- **`@Observable` + `@State`** view model driving a SwiftUI view (Observation framework).
- **`NavigationStack`, `LazyVGrid`, `ToolbarItem`** for the dashboard layout.
- **`os.Logger`** structured logging.
- **Swift Testing** (`@Test`, `#expect`, `@Suite`) for the first unit tests.

## Event Flow (this phase)

```
SampleApp launch
   → TrackLite.initialize(config:)         // stored under a lock
DashboardModel intent (button tap)
   → TrackLite.setUserId / track / flush   // stubs: build event + log in debugMode
   → DashboardModel updates local @Observable state
   → DebugDashboardView re-renders
```

No persistence or network yet — those layers are added in Phases 2–4 behind this same call sequence.

## Important Files Added

| Path | Purpose |
|------|---------|
| `Packages/TrackLite/Package.swift` | Package manifest; library + test target, Swift 6 mode. |
| `Packages/TrackLite/Sources/TrackLite/TrackLite.swift` | Public facade / entry point. |
| `.../Sources/TrackLite/Public/TrackLiteConfig.swift` | SDK configuration value type. |
| `.../Sources/TrackLite/Public/TrackLiteEvent.swift` | Public event domain model. |
| `.../Sources/TrackLite/Public/EventStatus.swift` | Event lifecycle status enum. |
| `.../Sources/TrackLite/Internal/TrackLiteLog.swift` | Internal debug logging wrapper. |
| `.../Tests/TrackLiteTests/PublicModelsTests.swift` | Model + facade smoke tests. |
| `SampleApp/SampleAppApp.swift` | App entry point; initializes the SDK. |
| `SampleApp/ContentView.swift` | Hosts the dashboard. |
| `SampleApp/DebugDashboardView.swift` | Placeholder debug dashboard UI. |
| `SampleApp/DashboardModel.swift` | `@Observable` view model bridging UI intents to the SDK. |
| `README.md`, `docs/PHASE_1_SUMMARY.md` | First documentation. |

## Important Types Added

| Type | Kind | Responsibility | Why it lives here |
|------|------|----------------|-------------------|
| `TrackLite` | `enum` (namespace) | The single public entry point / facade. | Public layer — the whole API funnels through one symbol. |
| `TrackLiteConfig` | `struct` | Immutable configuration passed at init. | Public layer — crosses into internal actors later, so `Sendable`. |
| `TrackLiteEvent` | `struct` | Public representation of a tracked event. | Public/domain — kept separate from the future persistence + wire types. |
| `EventStatus` | `enum` | Lifecycle state of an event. | Public — surfaced in the dashboard and queue. |
| `TrackLiteLog` | `enum` (namespace) | Debug-only logging. | Internal — never leaked to host apps. |
| `DashboardModel` | `@Observable class` | Translates UI intents into SDK calls. | SampleApp — presentation logic, not part of the SDK. |

## Folder Structure Changes

- New `Packages/TrackLite/` local package (with `Sources/TrackLite/{Public,Internal}` and `Tests/TrackLiteTests`).
- New `SampleApp/` app-source folder (replacing the template `TrackLite/` app folder).
- New `docs/` folder.

## Interview Notes

- **Why is the facade an `enum` and not a `class` singleton?** A caseless `enum` gives a namespace with no instantiable value and no accidental instances; static methods read naturally as `TrackLite.track(...)`. Shared state is isolated behind a lock (Phase 1) / actor (Phase 2) rather than a mutable singleton.
- **How do you keep a global entry point concurrency-safe in Swift 6?** Don't expose unsynchronized `static var`. Phase 1 guards state with `OSAllocatedUnfairLock`; Phase 2 moves coordination into an `actor`, and value types crossing the boundary are `Sendable`.
- **Why separate `TrackLiteEvent` (domain) from the persistence and DTO types?** Each layer changes for different reasons; mapping between a domain struct, an `@Model`, and a `Codable` DTO keeps storage and wire-format concerns from leaking into the public API.
- **Why is the app module named `SampleApp`?** A module can't cleanly `import` another module that shares its own name; renaming avoids the `TrackLite`/`TrackLite` collision.

## Learning Checklist

- ✅ Create a local Swift Package with a library product + test target
- ✅ Define a minimal public API surface (facade + value types)
- ✅ Enforce a public/internal boundary
- ✅ Make shared value types `Sendable`; guard shared state under strict concurrency
- ✅ Wire a SwiftUI app target to a local package dependency
- ✅ Drive a view with an `@Observable` view model
- ✅ Write first tests with Swift Testing
- □ Persist events with SwiftData (Phase 2)
- □ Coordinate through an actor-based manager (Phase 2)

## Future Improvements

- Replace the lock-guarded Phase 1 facade with a real `TrackLiteManager` **actor** (Phase 2).
- Add the SwiftData `EventEntity`, `EventStore`/`EventRepository`, and DTO + mappers so `track()` persists a `pending` event immediately (Phase 2).
- Surface real queue statistics to the dashboard so the placeholder zeros become live counts (Phase 5).
