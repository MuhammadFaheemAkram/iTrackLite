# Phase 5 — Dashboard + SDK Features

## Phase Goal

Make the SDK **observable and demonstrable**. The pipeline has worked since Phase 3, but its state was invisible — the dashboard showed placeholder zeros. This phase adds a public **statistics surface** (`TrackLite.statistics()`) and a small **debug-control surface** (`TrackLite.Debug`) for forcing connectivity and failure behavior, then rebuilds the sample app's dashboard on top of them so every earlier phase can be watched live.

## What Was Implemented

- **`TrackLiteStatistics`** — a public, `Sendable` snapshot: per-status `counts`, `total`, `currentUserId`, `lastUploadAt`, and `isOnline`, with `count(_:)`/`total` helpers and an `.empty` value.
- **`TrackLite.statistics()`** — public async reader returning the snapshot (empty before `initialize`).
- **Manager state** — records `lastUploadAt` when a flush actually attempts a batch; a `statistics()` builder; and a **connectivity override** (`connectivityOverride` + `effectiveOnline`) layered over the real monitor so the demo can force offline/online while production still follows `NWPathMonitor`.
- **`TrackLite.Debug`** — public demo controls: `setSimulatedOnline(_:)` (drives the override) and `setFailureRate(_:)` (tunes the fake backend).
- **`FakeAnalyticsService` → actor** with a settable `failureRate`, so the failure control is race-free.
- **Rebuilt dashboard** — `DashboardModel` polls `statistics()` once a second; `DebugDashboardView` shows a connectivity/last-upload banner, live PENDING/SENDING/SENT/FAILED tiles + total, the current user, a **network toggle**, a **failure-rate slider**, and the demo event buttons.
- **Tests** — 8 new tests (66 total): statistics value math, the manager statistics surface (counts/user/`lastUploadAt` set vs. nil), connectivity-override suppression/drain, and the settable failure rate.

## SDK Concepts Demonstrated

- **A read model separate from commands** — `statistics()` is a pure value snapshot; the UI polls it rather than reaching into internals.
- **Debug/demo surface kept off the main API** — `TrackLite.Debug` is a nested, clearly-scoped namespace so production callers aren't tempted by it.
- **Override layered over real behavior** — the connectivity override composes with the live monitor instead of replacing it.
- **Observability without new storage** — every stat is derived from the existing queue and manager state.

## iOS / Swift Concepts Demonstrated

- **`@Observable` polling loop** — a `.task`-driven `while !Task.isCancelled` refresh feeding SwiftUI.
- **SwiftUI two-way `Binding`** built by hand (`Binding(get:set:)`) to route `Toggle`/`Slider` changes through the view model into the SDK.
- **`contentTransition(.numericText())`** for animated count changes; `format: .percent` formatting.
- **Actor with mutable state** (`FakeAnalyticsService.failureRate`) adjusted safely at runtime.
- **Nested type accessing enclosing `private` members** in the same file (`TrackLite.Debug` → `state`/`enqueue`).

## Event Flow (this phase)

```
Dashboard (.task poll every 1s)
   → TrackLite.statistics()
   → TrackLiteManager.statistics()
        counts ← EventRepository.counts()
        + currentUserId + lastUploadAt + effectiveOnline
   → TrackLiteStatistics  → SwiftUI tiles / banner

Demo toggle  → TrackLite.Debug.setSimulatedOnline → manager.setConnectivityOverride
Demo slider  → TrackLite.Debug.setFailureRate    → FakeAnalyticsService.setFailureRate
```

## Important Files Added

| Path | Purpose |
|------|---------|
| `.../Public/TrackLiteStatistics.swift` | Public read-model snapshot for dashboards. |
| `Tests/.../StatisticsTests.swift` | Statistics value + manager surface + override + failure-rate tests. |

## Important Types Added

| Type | Kind | Responsibility | Why it lives in that layer |
|------|------|----------------|----------------------------|
| `TrackLiteStatistics` | `struct` | Read-only state snapshot. | Public — the dashboard's data contract. |
| `TrackLite.Debug` | `enum` (nested) | Demo/debug controls. | Public but scoped — kept apart from the core API. |

## Files Changed

- `TrackLiteManager` — `statistics()`, `lastUploadAt`, connectivity override (`effectiveOnline`, `setConnectivityOverride`, `reconcileConnectivity`).
- `TrackLite` — `statistics()`, `TrackLite.Debug`, retained `debugService`.
- `FakeAnalyticsService` — converted to an `actor` with `setFailureRate(_:)`.
- `SampleApp/DashboardModel` + `DebugDashboardView` — rebuilt on the live statistics surface with demo controls.

## Folder Structure Changes

None — the new public type sits in `Sources/TrackLite/Public/`.

## Interview Notes

- **Why expose statistics as a polled value instead of a live publisher?** A `Sendable` snapshot is simple, testable, and decoupled: the actor computes a value, the UI polls it. A stream/`AsyncSequence` would be a natural next step, but the value model keeps the public surface tiny and avoids leaking the actor.
- **Why is the connectivity override separate from the monitor value?** So the demo can force offline without discarding real connectivity: `effectiveOnline = override ?? pathOnline`. Production leaves the override `nil` and follows `NWPathMonitor`.
- **Why did `FakeAnalyticsService` become an actor?** The failure rate is now mutable at runtime (a demo control); an actor makes that mutation data-race-free while keeping `AnalyticsService` conformance.
- **Why keep `TrackLite.Debug` public but nested?** The dashboard needs it, and consumers may want it for their own debugging, but nesting signals it's not part of the everyday tracking API.
- **How is `lastUploadAt` defined?** It's stamped when a flush actually attempts a batch (not skipped, `batchCount > 0`), so an empty or offline-suppressed flush doesn't move it.

## Learning Checklist

- ✅ Design a `Sendable` read model and expose it via an async reader
- ✅ Poll async state into `@Observable` SwiftUI with a cancellable `.task`
- ✅ Route `Toggle`/`Slider` through hand-built bindings into an SDK
- ✅ Layer a debug override over real behavior without replacing it
- ✅ Mutate actor state safely at runtime
- ✅ Scope a debug surface as a nested public namespace
- □ Finalize docs (`SDK_DESIGN`, `EVENT_PIPELINE`, `RETRY_STRATEGY`), `.github/*`, and CI (Phase 6)

## Future Improvements

- Offer a `statistics` `AsyncSequence` so dashboards can subscribe instead of poll.
- Surface per-event detail (retry counts, next-retry time) in a drill-down list.
- Add a "clear queue" debug action and expose `UploadOutcome` history.
