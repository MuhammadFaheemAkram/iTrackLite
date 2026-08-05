# Phase 2 — Event Storage Layer

## Phase Goal

Give the SDK a **durable, concurrency-safe event queue**. Phase 1 shaped the public API; this phase makes `track()` actually *do* something safe and permanent: every event is written to disk as `pending` before any upload is ever attempted. This is the "no event is lost" guarantee at the heart of an analytics SDK, and it's also where the SDK's threading model is decided — a SwiftData store isolated inside an actor, coordinated by an actor-based manager.

## What Was Implemented

- **`EventEntity`** — the SwiftData `@Model` for a queued event (`id`, `name`, `timestamp`, `userId`, `payload`, `statusRaw`, `retryCount`).
- **`EventDTO`** — the `Codable` wire type (used by the Phase 3 upload pipeline).
- **`EventMapper`** — pure functions mapping domain ↔ persistence ↔ wire, plus JSON encode/decode of the property bag.
- **`StoredEvent`** — a `Sendable` snapshot (event + status + retryCount) so callers read queue state without touching a non-`Sendable` `EventEntity`.
- **`EventRepository`** — the storage protocol (save / pending / mark / incrementRetry / counts / allStored / deleteAll).
- **`EventStore`** — an `@ModelActor` actor implementing `EventRepository`: the actor-guarded SwiftData queue.
- **`ModelContainer.trackLite(inMemory:)`** — factory for the SDK's own container (on-disk in production, in-memory for tests).
- **`TrackLiteManager`** — an `actor` owning config + current user id, coordinating persistence via the repository.
- **Facade rewrite** — `TrackLite` now builds the container/store/manager on `initialize`, and forwards each mutating call to the manager through a **serial task chain** so calls apply in submission order without blocking the caller. `track()` persists a `pending` event immediately.
- **Tests** — 21 new tests across mapping, the SwiftData store, manager logic (protocol fake), and a 200-way actor-concurrency stress test.

## SDK Concepts Demonstrated

- **Durable-first pipeline** — persist locally *before* any network attempt, so a crash or offline period never drops events.
- **The SDK owns its persistence** — a dedicated `ModelContainer` so the host app's data stack is untouched.
- **Three-representation modeling** — domain (`TrackLiteEvent`), persistence (`EventEntity`), and wire (`EventDTO`) are distinct, bridged only by mappers.
- **Protocol-seam storage** — the manager depends on `EventRepository`, not SwiftData, so the store is swappable and testable.

## iOS / Swift Concepts Demonstrated

- **SwiftData**: `@Model`, `@Attribute(.unique)`, `ModelContainer`, `ModelConfiguration`, `FetchDescriptor`, `#Predicate`, `SortDescriptor`, `fetchCount`, and batch `delete(model:)`.
- **`@ModelActor`** — binding a `ModelContext` to an actor's executor so all SwiftData access stays in one isolation domain.
- **Actors & Swift 6 concurrency** — `TrackLiteManager` isolating mutable state; `Sendable` value types crossing actor boundaries.
- **Serial task chaining** — preserving call order across non-blocking, fire-and-forget public methods (`await previous?.value`).
- **Structured concurrency in tests** — `withTaskGroup` to hammer the queue from many tasks at once.

## Event Flow (this phase)

```
TrackLite.track(name:properties:)          // sync, non-blocking; captures timestamp
   → enqueue on the serial task chain
   → await TrackLiteManager.track(...)      // actor: attaches current userId
   → EventRepository.save(event)            // protocol
   → EventStore (@ModelActor)               // maps domain → EventEntity
   → modelContext.insert + save             // durable, status = pending
```

Reads for the dashboard/tests flow back the other way: `EventStore.allStored()` → `[StoredEvent]`.

## Important Files Added

| Path | Purpose |
|------|---------|
| `.../Internal/EventEntity.swift` | SwiftData persistence model for a queued event. |
| `.../Internal/EventDTO.swift` | Codable wire representation. |
| `.../Internal/StoredEvent.swift` | Sendable snapshot of event + queue metadata. |
| `.../Internal/EventMapper.swift` | Domain ↔ persistence ↔ wire mappers + payload JSON. |
| `.../Internal/EventRepository.swift` | Storage protocol (the domain-facing abstraction). |
| `.../Internal/EventStore.swift` | `@ModelActor` SwiftData queue implementing the protocol. |
| `.../Internal/ModelContainer+TrackLite.swift` | Factory for the SDK's own container. |
| `.../Internal/TrackLiteManager.swift` | Actor coordinator (owns config + user id). |
| `Tests/.../Support/FakeEventRepository.swift` | In-memory repository fake for manager tests. |
| `Tests/.../EventMapperTests.swift` | Mapping + payload round-trip tests. |
| `Tests/.../EventStoreTests.swift` | SwiftData store CRUD/status/retry tests. |
| `Tests/.../TrackLiteManagerTests.swift` | Manager identity + persistence tests. |
| `Tests/.../ActorConcurrencyTests.swift` | 200-way concurrent-track consistency test. |

## Important Types Added

| Type | Kind | Responsibility | Why it lives in that layer |
|------|------|----------------|----------------------------|
| `EventEntity` | `@Model class` | On-disk record. | Persistence — SwiftData-specific, never public. |
| `EventDTO` | `struct` | Network contract. | Wire — evolves with the backend, not the API. |
| `StoredEvent` | `struct` | Read snapshot with status/retry. | Internal — Sendable bridge off the store actor. |
| `EventMapper` | `enum` | Type conversions. | Internal — isolates mapping so layers stay decoupled. |
| `EventRepository` | `protocol` | Storage abstraction. | Domain — lets the manager depend on behavior, not SwiftData. |
| `EventStore` | `@ModelActor actor` | Durable, serialized queue. | Data — the single isolation domain for SwiftData. |
| `TrackLiteManager` | `actor` | Coordinates identity + persistence. | Application — the brain behind the facade. |

## Folder Structure Changes

No new folders — all SDK types land in the existing `Sources/TrackLite/Internal/`, and a `Tests/TrackLiteTests/Support/` folder now holds shared test doubles.

## Interview Notes

- **Why `@ModelActor` instead of passing a `ModelContext` around?** `ModelContext` is not `Sendable` and must be used from one thread. `@ModelActor` binds a context to the actor's executor, so every read/write is serialized on that actor — which is exactly why concurrent `track` calls can't corrupt or lose data.
- **How do you keep a synchronous, non-blocking public API in call order?** Chain the work: each enqueued `Task` first `await`s the previous task's value before running, forming a serial pipeline without ever blocking the caller.
- **Why persist before uploading?** Durability. If the app is killed or offline, the event is already on disk as `pending` and will be uploaded later; the network is treated as best-effort on top of a durable queue.
- **Why store status as a raw `String`?** SwiftData `#Predicate` filtering is most reliable over primitive stored properties; the enum is reconstructed on the way out by the mapper.
- **How is "no duplicated events" enforced?** `id` is `@Attribute(.unique)`, and the concurrency test asserts 200 concurrent tracks yield exactly 200 unique ids.

## Learning Checklist

- ✅ Model data with SwiftData (`@Model`, unique attributes, `ModelConfiguration`)
- ✅ Query with `FetchDescriptor` + `#Predicate` + `SortDescriptor`, and `fetchCount`
- ✅ Isolate a `ModelContext` with `@ModelActor`
- ✅ Coordinate mutable SDK state inside an `actor`
- ✅ Separate domain / persistence / wire types with mappers
- ✅ Hide a data source behind a protocol and fake it in tests
- ✅ Preserve ordering across non-blocking calls with a serial task chain
- ✅ Stress-test an actor queue with `withTaskGroup`
- □ Upload batches to a (fake) server (Phase 3)
- □ Transition statuses pending → sending → sent/failed during upload (Phase 3)

## Future Improvements

- Add the `AnalyticsService` protocol + `FakeAnalyticsService` and an `UploadManager` that reads `pending`, marks `sending`, uploads in batches, and marks `sent`/`failed` (Phase 3).
- Use `retryCount` to drive exponential backoff and gate uploads on network availability (Phase 4).
- Surface `counts()` / `allStored()` to the debug dashboard so the placeholder zeros become live values (Phase 5).
