# Screenshots

Real captures of the sample app's **debug dashboard**, running on an iPhone 17 simulator. Everything shown is read from the SDK's public `TrackLite.statistics()` surface, polled once a second.

## Queue with pending events

Two events tracked (a `screen_opened` and a `purchase`) sit as **pending**; six earlier events were already **sent**. A user id is set, the network is online, and the demo controls are visible.

<img src="screenshots/dashboard-queue.png" alt="Dashboard showing 2 pending and 6 sent events, user_664 set, online" width="320">

## After a flush

Tapping **Flush** uploads the pending batch through the fake backend: **pending → 0**, **sent → 8**, and the banner records the **last upload time**.

<img src="screenshots/dashboard-sent.png" alt="Dashboard after flush: 0 pending, 8 sent, last upload timestamp shown" width="320">

## Demo controls

The lower section exposes the debug tools: a **Network online** toggle (drives `TrackLite.Debug.setSimulatedOnline` to force offline/online) and a **Failure rate** slider (drives `TrackLite.Debug.setFailureRate` on the fake backend), plus the demo event buttons.

<img src="screenshots/dashboard-controls.png" alt="Demo controls: network toggle, failure-rate slider, and demo event buttons" width="320">

---

> Tip: run the **SampleApp** scheme, set the failure rate to 100% and tap a few demo events, then flush to watch events move into **failed** and retry on backoff; toggle the network off to see uploads suppressed and drain on reconnect.
