# Roadmap

TrackLite was built in six phases; all are complete. This document records that arc and the ideas that would come next.

## Completed phases

| Phase | Theme | Outcome |
|------:|-------|---------|
| 1 | SDK foundation | Local Swift Package, minimal public API, sample app + placeholder dashboard. |
| 2 | Event storage | SwiftData `EventEntity` + owned container, `EventRepository`/`EventStore` (actor), DTO + mappers, `track()` persists `pending`. |
| 3 | Processing pipeline | `AnalyticsService` + fake backend, `UploadManager`, batching, `pending → sending → sent/failed`. |
| 4 | Retry + background | Exponential backoff, dead-letter cutoff, `NetworkMonitor` (offline suppress / reconnect drain), `BGTaskScheduler`. |
| 5 | Dashboard + tools | `statistics()` surface, `TrackLite.Debug` controls, live debug dashboard. |
| 6 | Docs + CI | Full documentation set, `.github` templates, `ios-ci.yml`, real screenshots. |

## Future ideas

These are intentionally out of scope for the showcase but are natural next steps:

### Pipeline
- **Real backend** — a `URLSessionAnalyticsService` conforming to `AnalyticsService`, dropped in with no pipeline changes.
- **Partial-batch acceptance** — let the server accept some events in a batch and reject others.
- **Compression / payload size limits** on batches.

### Retry
- **Jitter** on the backoff to avoid synchronized retry storms.
- **Per-error classification** — permanent (4xx) vs retryable (5xx/timeout) failures.

### Observability
- A `statistics` **`AsyncSequence`** so dashboards subscribe instead of poll.
- Per-event **drill-down** (retry count, next-retry time) and an `UploadOutcome` history.

### SDK ergonomics
- **Typed event schemas** / a builder for `properties`.
- **Sampling** and **rate limiting** knobs in `TrackLiteConfig`.
- **Session** and **device/app metadata** auto-attached to events.

### Platform
- A foreground periodic-flush timer to complement `BGTaskScheduler`.
- watchOS / macOS host targets for the sample.

## Non-goals

- A real analytics service or hosted backend.
- Third-party dependencies — TrackLite stays first-party-only by design.
