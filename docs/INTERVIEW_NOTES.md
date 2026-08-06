# Interview Notes

Q&A tailored to TrackLite — the kinds of questions this project prepares you to answer, with short, defensible answers grounded in the actual code.

## Architecture & design

**Q: Walk me through the architecture.**
Four layers: a tiny public facade (`TrackLite`), an application layer of actors (`TrackLiteManager`, `UploadManager`), a domain layer of protocols (`EventRepository`, `AnalyticsService`, `NetworkMonitor`), and a data layer of concrete implementations (SwiftData `EventStore`, `FakeAnalyticsService`, `NWPathNetworkMonitor`). An event has three representations — domain, persistence, wire — bridged only by mappers.

**Q: Why three types for one event?**
Each changes for a different reason: the public `TrackLiteEvent` is the API contract, `EventEntity` is the database schema (with queue metadata like `status`/`retryCount`), and `EventDTO` is the network contract. Coupling them would make a DB migration or a wire-format change ripple into the public API.

**Q: How did you keep the public API stable?**
Everything non-essential is `internal`. The internals were rebuilt across five phases (storage → pipeline → retry → dashboard) and the six public methods never changed shape. The compatibility surface is deliberately tiny.

## Concurrency

**Q: How do you guarantee no event is lost under concurrency?**
The store is an `@ModelActor`, so all SwiftData access is serialized on one isolation domain. A stress test fires 200 concurrent `track` calls and asserts exactly 200 unique persisted events. Events are also persisted *before* any upload, so a crash can't lose them.

**Q: The public `track()` is synchronous but the store is an actor — how?**
The facade forwards each call onto a serial `Task` chain (`await previous?.value` before running the next), so calls are non-blocking yet execute in submission order. `track` returns immediately; the persistence happens on the actor.

**Q: What is actor reentrancy and where did it bite you?**
While an actor method is suspended on an `await`, the actor can start another queued call. In `UploadManager`, a second `upload()` could start during the first's network wait and re-read the queue. The fix: set `isUploading = true` synchronously before the first `await`, so the reentrant run coalesces. There's a test with two overlapping runs proving each event uploads once.

**Q: Why `Sendable` everywhere?**
Swift 6 strict concurrency requires values crossing actor boundaries to be `Sendable`. Config, event, snapshot, and statistics types are all `Sendable` value types.

## Persistence

**Q: Why SwiftData, and how does it relate to Core Data?**
It's the modern first-party store and pairs naturally with actors via `@ModelActor`. `@Model` ≈ `NSManagedObject`, `ModelContainer` ≈ `NSPersistentContainer`, `ModelContext` ≈ `NSManagedObjectContext`, `#Predicate`/`FetchDescriptor` ≈ `NSPredicate`/`NSFetchRequest`. The SDK owns its own container so it never touches the host app's stack.

**Q: Why store `status` as a string?**
SwiftData `#Predicate` filtering is most reliable over primitive stored properties, so `statusRaw: String` is persisted and the `EventStatus` enum is reconstructed by the mapper.

## Reliability

**Q: Describe the retry strategy.**
Exponential backoff: 1 → 2 → 4 → 8 minutes, doubling, capped at `maxRetryCount` (default 5), after which the event is dead-lettered as a durable `failed` record. Timing comes from persisted `retryCount` + `lastAttemptAt`, so it survives app restarts — there's no in-memory timer to lose.

**Q: How do retries actually fire without a timer?**
Every upload run (manual flush, reconnect drain, or background task) first requeues *due* failed events (backoff elapsed, retries remaining) back to `pending`, then uploads them. No dedicated scheduler needed.

**Q: How is offline handled?**
A `NetworkMonitor` exposes an `AsyncStream<Bool>`. Offline suppresses `flush()` entirely (events keep persisting as `pending`); the offline→online transition drains the queue. This keeps the retry budget for real server failures, not known-offline periods.

**Q: How does background upload work?**
`BackgroundUploadScheduler` registers a `BGProcessingTaskRequest` (iOS-only, `#if os(iOS)`), runs a flush, and reschedules ~every `flushInterval`. The host app lists the identifier in `Info.plist` and calls `TrackLite.registerBackgroundUploads()` at launch.

## Testing

**Q: How do you test time-based retry without flaky sleeps?**
Control the data, not the clock: set `lastAttemptAt` to "an hour ago" vs "now" and let the policy compare against the real `now`. Randomness in the fake backend is driven to `0`/`1` extremes for determinism.

**Q: How do you test the network/storage without a device or server?**
Protocol seams: `EventRepository`, `AnalyticsService`, `NetworkMonitor` all have in-memory fakes, and SwiftData runs with an in-memory `ModelContainer`. The package even builds/tests on macOS, so CI runs `swift test` with no simulator.

## Product/tradeoffs

**Q: What would you add for production?**
A real `URLSession` backend (drop-in via `AnalyticsService`), jitter on backoff, per-error retry classification, sampling/rate-limiting in config, and a `statistics` `AsyncSequence` for push-based dashboards. See `ROADMAP.md`.
