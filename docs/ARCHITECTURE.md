# Architecture

TrackLite is a small analytics SDK with one guiding rule: **no event is lost.** Everything else — batching, retry, background upload, connectivity handling — is built on top of a durable local queue, behind a tiny public facade.

## Layers

```
┌─────────────────────────────────────────────────────────────┐
│ Public API      TrackLite (facade)  ·  TrackLiteConfig        │
│                 TrackLiteEvent · EventStatus · Statistics     │
├─────────────────────────────────────────────────────────────┤
│ Application     TrackLiteManager (actor)                      │
│                 UploadManager (actor)  ·  BackoffPolicy       │
├─────────────────────────────────────────────────────────────┤
│ Domain          EventRepository (protocol)                    │
│                 AnalyticsService (protocol) · NetworkMonitor  │
├─────────────────────────────────────────────────────────────┤
│ Data            EventStore (@ModelActor)  ·  EventEntity       │
│                 FakeAnalyticsService · NWPathNetworkMonitor   │
│                 EventDTO · EventMapper · BGTaskScheduler      │
└─────────────────────────────────────────────────────────────┘
```

- **Public API** — the only symbols host apps touch. Six lifecycle/tracking methods plus a read-only `statistics()` and a scoped `Debug` namespace.
- **Application** — actors that own state and coordinate work: `TrackLiteManager` (config, user id, connectivity) and `UploadManager` (batching, transitions, retry requeue).
- **Domain** — the protocols the application depends on: storage (`EventRepository`), network (`AnalyticsService`), connectivity (`NetworkMonitor`). This is the seam that makes everything testable and swappable.
- **Data** — concrete implementations: SwiftData (`EventStore`), the fake backend, the real path monitor, and the type mappers.

## The three event representations

A single logical event has three shapes, bridged only by `EventMapper`:

| Representation | Type | Layer | Why |
|----------------|------|-------|-----|
| Domain | `TrackLiteEvent` | Public | Immutable value the API exposes. |
| Persistence | `EventEntity` (`@Model`) | Data | On-disk record with queue metadata (`status`, `retryCount`, `lastAttemptAt`). |
| Wire | `EventDTO` (`Codable`) | Data | What gets uploaded; evolves with the backend. |

Keeping them separate means the public API, the database schema, and the network contract can each change for their own reasons without dragging the others along.

## Concurrency model

TrackLite is built for Swift 6 strict concurrency:

- **`TrackLiteManager`** is an `actor` owning the mutable SDK state (current user, connectivity, last-upload time).
- **`EventStore`** is an `@ModelActor`, binding a SwiftData `ModelContext` to a single isolation domain — so concurrent `track` calls can never corrupt or lose data.
- **`UploadManager`** is an `actor` that guards against overlapping runs (actor-reentrancy safe via an `isUploading` flag).
- The **facade** exposes synchronous, non-blocking methods and forwards each to the manager through a **serial task chain**, preserving call order (a `setUserId` before a `track` always applies first) without ever blocking the caller.
- Value types crossing actor boundaries (`TrackLiteConfig`, `TrackLiteEvent`, `StoredEvent`, `TrackLiteStatistics`) are `Sendable`.

## Data flow (end to end)

```mermaid
flowchart TD
    A["TrackLite.track(name:properties:)"] --> B["serial task chain"]
    B --> C["TrackLiteManager (actor)"]
    C --> D["EventRepository.save()"]
    D --> E["EventStore @ModelActor → SwiftData (pending)"]

    F["flush() / reconnect / BGTask"] --> C
    C --> G["UploadManager.upload()"]
    G --> H["requeue due failures (backoff)"]
    G --> I["batch pending → sending"]
    I --> J["AnalyticsService.upload()"]
    J -->|success| K["mark sent"]
    J -->|failure| L["markFailed + retryCount++"]

    M["NetworkMonitor.isOnline (AsyncStream)"] --> C
    N["Dashboard poll"] --> O["TrackLite.statistics()"] --> C
```

See [`SDK_DESIGN.md`](SDK_DESIGN.md) for the public-API rationale, [`EVENT_PIPELINE.md`](EVENT_PIPELINE.md) for the upload lifecycle, and [`RETRY_STRATEGY.md`](RETRY_STRATEGY.md) for backoff.

## SwiftData → Core Data mapping

The durable queue uses **SwiftData** with the SDK's own `ModelContainer`, so the host app's stack is untouched. The concepts map closely onto Core Data: `@Model` ≈ `NSManagedObject` entity, `ModelContainer` ≈ `NSPersistentContainer`, `ModelContext` ≈ `NSManagedObjectContext`, and `#Predicate`/`FetchDescriptor` ≈ `NSPredicate`/`NSFetchRequest`. A lightweight SQLite or append-only file store would be a viable dependency-free alternative.
