# TrackLite

A production-inspired iOS **analytics SDK**, delivered as a local **Swift Package** and demonstrated by a small SwiftUI **sample app**. Think of a simplified Firebase Analytics / Mixpanel / Amplitude / PostHog client — event tracking, a durable local queue, batching, retry with backoff, and background upload — but backed by a fake server so it runs entirely offline.

> **The goal is the SDK, not the app.** The sample app exists only to integrate, exercise, and debug TrackLite the way a real host app would.

---

## Status

Built in strict phases. **Phases 1–5 are complete.**

| Phase | Focus | State |
|------|-------|-------|
| 1 | SDK foundation: package + sample app wiring, public API skeleton | ✅ Done |
| 2 | Event storage layer (SwiftData + actor queue) | ✅ Done |
| 3 | Analytics processing pipeline (batching, upload) | ✅ Done |
| 4 | Retry + background upload | ✅ Done |
| 5 | Debug dashboard + SDK features | ✅ Done |
| 6 | Documentation & CI | ⏳ Planned |

As of Phase 5 the SDK is observable: `TrackLite.statistics()` returns a live snapshot (per-status counts, current user, last upload time, connectivity), and the sample app's **debug dashboard** polls it once a second to show the real queue. A scoped `TrackLite.Debug` surface adds demo controls to force the network offline/online and change the fake backend's failure rate.

---

## Why TrackLite

- **No event loss by design** — events will persist locally *before* any upload attempt, and failures are retried.
- **Clean, minimal public surface** — six methods and three value types; everything else is `internal`.
- **Modern Swift** — Swift 6 language mode, strict concurrency, actors, `async/await`, SwiftData, and `BGTaskScheduler`.
- **Drop-in package** — a host app adds one local SPM dependency and calls `TrackLite.initialize(...)`.

---

## Repository layout

```
TrackLite/                      repo root (Xcode project)
├── Packages/
│   └── TrackLite/              the SDK — a local Swift Package
│       ├── Package.swift
│       └── Sources/TrackLite/
│           ├── TrackLite.swift        public facade
│           ├── Public/                config, event, status (public API)
│           └── Internal/              logging, and later: queue/storage/upload/retry
│       └── Tests/TrackLiteTests/
├── SampleApp/                  SwiftUI app that depends on the TrackLite package
├── TrackLite.xcodeproj
└── docs/
```

> **Note on naming:** the app target/module is `SampleApp` (not `TrackLite`) so that host code can `import TrackLite` without colliding with the app's own module.

---

## Public API

```swift
import TrackLite

TrackLite.initialize(config: TrackLiteConfig(apiKey: "demo_key", debugMode: true))
TrackLite.registerBackgroundUploads()   // optional: periodic background flush (iOS)
TrackLite.setUserId("user_123")
TrackLite.track(name: "screen_opened", properties: ["screen": "Home"])
TrackLite.track(name: "button_clicked")
TrackLite.flush()
TrackLite.clearUser()
TrackLite.shutdown()
```

### Public models

```swift
public struct TrackLiteConfig: Sendable {
    public var apiKey: String
    public var batchSize: Int          // default 20
    public var flushInterval: Duration // default .seconds(900)
    public var maxRetryCount: Int      // default 5
    public var debugMode: Bool         // default false
}

public struct TrackLiteEvent: Sendable, Identifiable {
    public let id: UUID
    public let name: String
    public let timestamp: Date
    public let userId: String?
    public let properties: [String: String]
}

public enum EventStatus: String, Sendable { case pending, sending, sent, failed }
```

---

## Architecture (target design)

```
Public API (TrackLite facade)
   → TrackLiteManager (actor)      owns config + user id, coordinates everything
   → EventRepository               save / read / mark events
   → SwiftData event queue         durable, actor-guarded
   → UploadManager                 batching + retry
   → AnalyticsService (fake)       uploads batches
   → mark SENT / FAILED
Background: BGTaskScheduler → periodic flush.   Manual: TrackLite.flush() → immediate flush.
```

Phase 1 ships the facade and public models; the layers below the facade are introduced phase by phase.

---

## Requirements

- Xcode 16 or newer (developed on Xcode 26.6).
- iOS 17.0+ deployment target.
- Swift 6 (the SDK builds in Swift 6 language mode with strict concurrency).
- No third-party dependencies.

## How to run

1. Open `TrackLite.xcodeproj` in Xcode.
2. Select the **SampleApp** scheme and an iOS 17+ simulator.
3. Build & run. The app opens on the debug dashboard.

Run the SDK's unit tests from the command line:

```bash
cd Packages/TrackLite && swift test
```

or from Xcode via the **TrackLite** package scheme.

---

## Sample app

The sample app is a single **debug dashboard** that integrates the SDK: it initializes TrackLite at launch, sets/clears a user id, and fires demo `screen_opened`, `button_clicked`, and `purchase` events. It polls `TrackLite.statistics()` once a second to show live queue counts (pending / sending / sent / failed), the total, the current user, connectivity, and the last upload time — plus demo controls (via `TrackLite.Debug`) to force the network offline/online and change the fake backend's failure rate.

---

## SwiftData → Core Data note

The durable event queue (added in Phase 2) uses **SwiftData** with the SDK's own `ModelContainer`, so the host app's data stack is never touched. SwiftData maps closely onto Core Data: an `@Model` class ≈ an `NSManagedObject` entity, the `ModelContainer` ≈ an `NSPersistentContainer`, and the `ModelContext` ≈ an `NSManagedObjectContext`. A lightweight SQLite or append-only file store would be a reasonable alternative for a dependency-free build.

---

## Documentation

- [`docs/PHASE_1_SUMMARY.md`](docs/PHASE_1_SUMMARY.md) — Phase 1 walkthrough and learning notes.
- [`docs/PHASE_2_SUMMARY.md`](docs/PHASE_2_SUMMARY.md) — Phase 2: the event storage layer.
- [`docs/PHASE_3_SUMMARY.md`](docs/PHASE_3_SUMMARY.md) — Phase 3: the analytics processing pipeline.
- [`docs/PHASE_4_SUMMARY.md`](docs/PHASE_4_SUMMARY.md) — Phase 4: retry, offline handling, and background upload.
- [`docs/PHASE_5_SUMMARY.md`](docs/PHASE_5_SUMMARY.md) — Phase 5: statistics surface and the debug dashboard.

Further design docs (`SDK_DESIGN.md`, `EVENT_PIPELINE.md`, `RETRY_STRATEGY.md`, `ARCHITECTURE.md`, testing and learning notes) are finalized in Phase 6.

---

## Roadmap

See the phase table above. Highlights still to come: durable SwiftData queue, batched upload against a fake server, exponential-backoff retry, `BGTaskScheduler` background flush, offline handling via a network monitor, and a live debug dashboard.

---

## License

MIT (added in the documentation phase).
