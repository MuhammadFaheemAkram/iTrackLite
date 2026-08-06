# Security Policy

## Scope

TrackLite is a learning/portfolio SDK backed by a **fake, in-process analytics server** — it makes no real network requests and stores only the analytics events the host app tracks, in the SDK's own local SwiftData store. There is no authentication, no remote endpoint, and no transmission of data off-device.

## Data handling notes

- Events are persisted **locally** in a dedicated `ModelContainer` owned by the SDK; the host app's data store is never touched.
- Event `properties` are developer-supplied `[String: String]`. Host apps should avoid tracking secrets or personally identifiable information in event names or properties.
- The `apiKey` in `TrackLiteConfig` is a placeholder for the demo and is not transmitted anywhere.

## Reporting a Vulnerability

If you discover a security issue in the SDK code (for example, a way local data could be corrupted or leaked), please email **muhammadfaheem004@gmail.com** with:

- a description of the issue,
- steps to reproduce,
- and the affected version/commit.

Please do not open a public issue for sensitive reports. You can expect an acknowledgment within a few days.

## Supported Versions

This is a showcase project; the `main` branch is the only supported version.
