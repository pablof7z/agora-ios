# OpenTelemetry Tracing Setup

This document describes the OpenTelemetry (OTLP) distributed tracing implementation in Agora-iOS.

## Overview

OpenTelemetry distributed tracing has been added to Agora-iOS to enable observability and debugging of operations across the app. Traces are exported to a configurable OTLP endpoint (typically Jaeger) for visualization and analysis.

## Implementation

### 1. Dependencies

Added to `AgoraPackage/Package.swift`:
- `opentelemetry-swift` (1.10.0+) - Provides OpenTelemetry SDK and HTTP exporter

### 2. TracingService

Location: `/Users/pablofernandez/Work/Agora-iOS/AgoraPackage/Sources/AgoraFeature/Services/TracingService.swift`

A singleton service that manages OpenTelemetry tracing:
- **Enable/disable toggle**: Controls whether tracing is active
- **Configurable endpoint**: OTLP HTTP endpoint URL (default: `http://localhost:4318`)
- **Settings persistence**: Stored in UserDefaults
- **Main thread actor**: All operations are @MainActor isolated

Key API methods:
```swift
// Start a span manually
let span = TracingService.shared.startSpan("operation_name", attributes: ["key": "value"])
defer { span?.end() }

// Wrap an async operation with automatic span lifecycle
let result = try await TracingService.shared.withSpan("operation_name", attributes: [:]) {
    // Your async code here
}
```

### 3. Settings UI

Location: `/Users/pablofernandez/Work/Agora-iOS/AgoraPackage/Sources/AgoraFeature/Views/Settings/DeveloperTools/TracingSettingsView.swift`

A SwiftUI view for configuring tracing:
- Enable/disable toggle
- Endpoint URL configuration
- Current status display
- Help text explaining OTLP

Accessible from: **Settings → Developer Tools → OpenTelemetry Tracing**

### 4. Example Instrumentation

The `ComposeView.publish()` function has been instrumented as an example:

```swift
let (event, _) = try await TracingService.shared.withSpan("publish_post", attributes: [
    "kind": String(kind),
    "content_length": String(contentToPublish.count),
    "is_reply": String(replyTo != nil)
]) {
    // NDK publish operation
}
```

## Usage

### Running Jaeger Locally

The easiest way to test tracing is to run Jaeger locally with Docker:

```bash
docker run -d --name jaeger \
  -e COLLECTOR_OTLP_ENABLED=true \
  -p 16686:16686 \
  -p 4318:4318 \
  jaegertracing/all-in-one:latest
```

Then:
1. Open the app
2. Go to **Settings → Developer Tools → OpenTelemetry Tracing**
3. Toggle **Enable Tracing** on
4. The default endpoint (`http://localhost:4318`) should work if Jaeger is running locally
5. Perform app operations (e.g., publish a post)
6. View traces at http://localhost:16686

### Custom Endpoint

To use a different OTLP endpoint:
1. Go to **Settings → Developer Tools → OpenTelemetry Tracing**
2. Enter your endpoint URL (e.g., `https://your-jaeger.com:4318`)
3. Tap **Save Endpoint**
4. Toggle tracing on

The service automatically appends `/v1/traces` to the endpoint if not present.

## Adding Instrumentation

To instrument additional operations:

### Simple Span
```swift
let span = TracingService.shared.startSpan("my_operation", attributes: [
    "user_id": userId,
    "action": "fetch"
])
defer { span?.end() }

// Your code here
```

### Async Operation with Error Handling
```swift
let result = try await TracingService.shared.withSpan("async_operation", attributes: [
    "param": value
]) {
    try await someAsyncOperation()
}
// Span automatically ends with success/error status
```

## Architecture Notes

- **Thread Safety**: TracingService is @MainActor isolated
- **Performance**: When tracing is disabled, all span operations are no-ops
- **No backwards compatibility**: Uses modern Swift Concurrency patterns only
- **iOS 17+**: Leverages @Observable macro for reactive state management

## Files Modified

1. `/Users/pablofernandez/Work/Agora-iOS/AgoraPackage/Package.swift` - Added OpenTelemetry dependency
2. `/Users/pablofernandez/Work/Agora-iOS/AgoraPackage/Sources/AgoraFeature/Services/TracingService.swift` - New service
3. `/Users/pablofernandez/Work/Agora-iOS/AgoraPackage/Sources/AgoraFeature/Views/Settings/DeveloperTools/TracingSettingsView.swift` - New settings view
4. `/Users/pablofernandez/Work/Agora-iOS/AgoraPackage/Sources/AgoraFeature/Views/Settings/DeveloperTools/DeveloperToolsView.swift` - Added navigation link
5. `/Users/pablofernandez/Work/Agora-iOS/AgoraPackage/Sources/AgoraFeature/Views/Compose/ComposeView.swift` - Example instrumentation

## Next Steps

Consider instrumenting these key operations:
- NDK event fetching
- Relay connections/disconnections
- Database queries (NostrDB operations)
- Lightning/Cashu payment flows
- Authentication operations

