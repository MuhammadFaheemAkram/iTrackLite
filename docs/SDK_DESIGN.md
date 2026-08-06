# SDK Design

This document explains *why* TrackLite's public surface looks the way it does, and the principles behind the internals.

## Design goals

1. **Never lose an event.** Persist locally before any upload attempt; treat the network as best-effort on top of a durable queue.
2. **Tiny public surface.** A host app should learn the SDK in a minute. Everything not essential is `internal`.
3. **Swift-6-native concurrency.** Actors for state, `Sendable` values across boundaries, no locks leaking into the API.
4. **Testable by construction.** Every side-effecting collaborator (storage, network, connectivity) is a protocol with a fake.
5. **A fake backend that behaves like a real one.** Latency, random failures, batching, retry — all exercisable offline.

## The public API

```swift
// Lifecycle
TrackLite.initialize(config: TrackLiteConfig)
TrackLite.shutdown()
TrackLite.registerBackgroundUploads()      // iOS background flush

// Identity
TrackLite.setUserId(_ id: String)
TrackLite.clearUser()

// Tracking
TrackLite.track(name: String, properties: [String: String] = [:])
TrackLite.flush()

// Observability
await TrackLite.statistics() -> TrackLiteStatistics

// Demo/debug (scoped)
TrackLite.Debug.setSimulatedOnline(_ online: Bool)
TrackLite.Debug.setFailureRate(_ rate: Double)
```

### Why a caseless `enum` facade?

`TrackLite` is a `public enum` with only static members — a namespace with no instantiable value and no accidental singletons. Calls read naturally (`TrackLite.track(...)`), and the mutable state lives behind an `actor`, not in a global `var`.

### Why the tracking methods are synchronous

`track`, `setUserId`, `flush`, etc. return immediately and never block the caller — analytics must never slow down app code. Each call is forwarded to the actor through a **serial task chain**:

```swift
private static func enqueue(_ op: @escaping @Sendable (TrackLiteManager) async -> Void) {
    state.withLock { rt in
        guard let manager = rt.manager else { return }
        let previous = rt.tail
        rt.tail = Task { await previous?.value; await op(manager) }   // FIFO, non-blocking
    }
}
```

Each enqueued `Task` awaits the previous one, so operations run in submission order (a `setUserId` before a `track` is always applied first) without the caller awaiting anything.

### Why reads are `async`

`statistics()` reads actor-isolated state and the queue, so it's `async`. The dashboard polls it; a value snapshot (`TrackLiteStatistics`) keeps the actor's internals from leaking.

### Why `Debug` is nested and public

The sample dashboard needs to force offline and tune the failure rate; consumers may want the same for their own debugging. Nesting it under `TrackLite.Debug` keeps those controls clearly out of the everyday API.

## Public models

- `TrackLiteConfig` — `apiKey`, `batchSize` (20), `flushInterval` (900s), `maxRetryCount` (5), `debugMode`. A `Sendable` value handed to the actor.
- `TrackLiteEvent` — `id`, `name`, `timestamp`, `userId`, `properties`. Immutable domain value.
- `EventStatus` — `pending` / `sending` / `sent` / `failed`.
- `TrackLiteStatistics` — counts, total, current user, last upload time, connectivity.

## Dependency inversion

The application layer depends only on protocols:

```swift
protocol EventRepository: Sendable { … }      // storage
protocol AnalyticsService: Sendable { … }      // network
protocol NetworkMonitor: Sendable { … }        // connectivity
```

Production wires in `EventStore` (SwiftData), `FakeAnalyticsService`, and `NWPathNetworkMonitor`; tests wire in in-memory fakes. The `TrackLiteManager` cannot tell the difference — which is exactly what makes it testable.

## What is deliberately *not* in the public API

- The queue types (`EventEntity`, `EventDTO`, `StoredEvent`), mappers, upload manager, backoff policy, and scheduler are all `internal`.
- There is no way to reach the `ModelContainer` or the network layer from outside — the SDK owns them.

This keeps the compatibility surface small: the internals were rewritten across five phases without the public API changing shape.
