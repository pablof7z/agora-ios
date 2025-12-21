# AgoraLogger - Structured Logging for LLM Debugging

## Overview

AgoraLogger provides comprehensive, structured logging designed specifically for debugging with AI assistance. All logs are captured in a circular buffer and can be exported as structured JSON or compact text for analysis.

## Features

- **Structured Logs**: Key-value pairs for easy parsing
- **Circular Buffer**: Stores last 1000 log entries
- **Multiple Export Formats**: JSON (for LLM analysis) or compact text
- **Categories**: Organized by app feature (Feed, Compose, Profile, Wallet, etc.)
- **Log Levels**: DEBUG, INFO, WARNING, ERROR
- **Automatic NDK Integration**: Logs are forwarded to NDKLogger for console output

## Usage

### Basic Logging

```swift
// Simple info log
AgoraLogger.shared.info("user_logged_in", category: .auth)

// Log with context
AgoraLogger.shared.info("post_created", category: .compose, context: [
    "content_length": "142",
    "has_media": "true"
])

// Error logging with full stack trace
AgoraLogger.shared.error("network_request_failed", category: .feed, error: error, context: [
    "endpoint": "/api/posts",
    "retry_count": "3"
])
```

### Convenience Methods

```swift
// Log user actions
AgoraLogger.shared.userAction("tap_profile", screen: "FeedView", details: [
    "user_id": "abc123"
])

// Log feed operations
AgoraLogger.shared.feedOperation("load_posts", filter: [
    "kind": "1",
    "limit": "50"
])

// Log publish attempts
AgoraLogger.shared.publishAttempt(kind: 1, contentLength: 280, hasReplyTo: false)
AgoraLogger.shared.publishSuccess(kind: 1, eventId: "event123...")
AgoraLogger.shared.publishFailed(kind: 1, error: someError)
```

### Exporting Logs

```swift
// Export as JSON for LLM analysis (last 100 entries)
let jsonLogs = AgoraLogger.shared.exportForLLM(lastN: 100)

// Export as compact text (last 50 entries)
let compactLogs = AgoraLogger.shared.exportCompact(lastN: 50)

// Access raw log entries
let logs = AgoraLogger.shared.recentLogs

// Clear all logs
AgoraLogger.shared.clear()
```

## Log Categories

| Category | Use Case |
|----------|----------|
| `.feed` | Feed loading, filtering, pagination |
| `.compose` | Post creation, replies, publishing |
| `.profile` | Profile editing, viewing |
| `.onboarding` | New user onboarding flow |
| `.invite` | Invite creation and acceptance |
| `.wallet` | Lightning payments, invoices |
| `.navigation` | Screen transitions, deep links |
| `.auth` | Authentication, key management |
| `.error` | Unhandled errors |

## Log Levels

- **DEBUG**: Detailed diagnostic information (not shown in production)
- **INFO**: General informational messages about app flow
- **WARNING**: Potentially problematic situations
- **ERROR**: Error events with full stack traces

## Integration with UI

A `LogExportView` is provided for easy log export:

```swift
NavigationLink("Debug Logs") {
    LogExportView()
}
```

Users can:
- View recent activity in real-time
- Export full logs for sharing
- Clear log buffer
- See total log count

## Best Practices

1. **Log All User Actions**: Every tap, navigation, and significant UI interaction
2. **Log All Network Calls**: Attempts, successes, and failures
3. **Include Context**: Add relevant parameters as context dictionary
4. **Use Structured Keys**: Consistent naming (snake_case) for easy parsing
5. **Don't Log Sensitive Data**: Never log private keys, mnemonics, or personal info
6. **Log Before and After**: Log attempts before operations, results after

## Example: Complete User Flow

```swift
// User taps compose button
AgoraLogger.shared.userAction("tap_compose", screen: "FeedView")

// User enters content
AgoraLogger.shared.debug("content_edited", category: .compose, context: [
    "length": String(content.count)
])

// User submits
AgoraLogger.shared.publishAttempt(kind: 1, contentLength: content.count, hasReplyTo: false)

// Publish succeeds
AgoraLogger.shared.publishSuccess(kind: 1, eventId: event.id)

// Or fails
AgoraLogger.shared.publishFailed(kind: 1, error: error)
```

## Debugging with Logs

When a user reports an issue:

1. Ask them to navigate to Settings → Debug Logs
2. Tap "Export Full Logs"
3. Share the exported text via the share sheet
4. Paste into conversation with LLM for analysis

The structured format makes it easy for AI to:
- Identify error patterns
- Trace user flow leading to issue
- Spot missing context or incorrect parameters
- Suggest specific fixes based on actual behavior

## Thread Safety

AgoraLogger uses `@MainActor` isolation to ensure thread-safe access. All logging calls must be made from the main actor context.
