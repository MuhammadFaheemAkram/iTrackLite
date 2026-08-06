# Changelog

All notable changes to TrackLite are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project builds
in strict phases.

## [1.0.0] — 2026-08-06

First complete release of the TrackLite showcase SDK.

### Phase 6 — Documentation & CI
- Full documentation set: `SDK_DESIGN`, `EVENT_PIPELINE`, `RETRY_STRATEGY`, `ARCHITECTURE`, `TESTING`, `LEARNING_NOTES`, `INTERVIEW_NOTES`, `ROADMAP`, `SCREENSHOTS`.
- Repository files: `LICENSE` (MIT), `CONTRIBUTING`, `CODE_OF_CONDUCT`, `SECURITY`, this changelog.
- `.github/` issue + PR templates and the `ios-ci.yml` GitHub Actions workflow (build + test the package and build the sample app).
- Real dashboard screenshots added to the docs.

### Phase 5 — Dashboard + SDK features
- Public `TrackLiteStatistics` snapshot and `TrackLite.statistics()` reader.
- `TrackLite.Debug` demo controls (`setSimulatedOnline`, `setFailureRate`); connectivity override; `FakeAnalyticsService` became an actor with a settable failure rate.
- Debug dashboard rebuilt on the live statistics surface.

### Phase 4 — Retry + background upload
- Exponential-backoff `BackoffPolicy`, persisted `lastAttemptAt`, retry requeue with a dead-letter cutoff.
- `NetworkMonitor` (`NWPathMonitor`) — offline suppresses uploads, reconnect drains the queue.
- `BGTaskScheduler` background upload registration; `maxRetryCount` config.

### Phase 3 — Analytics processing pipeline
- `AnalyticsService` protocol + `FakeAnalyticsService`; `UploadManager` with batching and `pending → sending → sent/failed` transitions.

### Phase 2 — Event storage layer
- SwiftData `EventEntity` + owned `ModelContainer`; `EventRepository` + actor-isolated `EventStore`; DTO + mappers; `track()` persists as `pending`; actor-based `TrackLiteManager`.

### Phase 1 — SDK foundation
- Local Swift Package, public API skeleton (`TrackLite` facade, `TrackLiteConfig`, `TrackLiteEvent`, `EventStatus`), sample app + placeholder dashboard.
