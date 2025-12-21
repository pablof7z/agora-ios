## Summary

<!-- Brief description of what this PR does -->

## Changes

<!-- List the main changes -->

-

## Testing

<!-- How was this tested? -->

- [ ] Unit tests added/updated
- [ ] Manual testing performed
- [ ] Tested on device (if UI changes)

## Quality Checklist

<!-- All boxes must be checked before merge -->

### Code Quality

- [ ] No TODOs, FIXMEs, or HACKs added
- [ ] No force unwraps (`!`) without absolute certainty
- [ ] No `print()` statements (use Logger/os_log)
- [ ] No backwards compatibility code or deprecation shims
- [ ] Functions are under 50 lines
- [ ] Files are under 500 lines

### Architecture

- [ ] Follows MV pattern (no ViewModels)
- [ ] Uses `@State`, `@Observable`, `@Environment` appropriately
- [ ] Uses `.task` modifier for async work (not `Task {}` in onAppear)
- [ ] Uses Swift Concurrency (no DispatchQueue, no Combine)
- [ ] No unnecessary abstractions or wrappers

### Modern Swift

- [ ] Uses `async/await` instead of completion handlers
- [ ] Uses `@MainActor` for UI code
- [ ] Proper Sendable conformance where needed
- [ ] Uses value types (structs) where appropriate

### Testing

- [ ] Tests use Swift Testing framework (`@Test`, `#expect`)
- [ ] Tests cover happy path and edge cases
- [ ] No flaky tests added

## Screenshots/Videos

<!-- If UI changes, add before/after screenshots -->

## Related Issues

<!-- Link to related issues: Fixes #123, Closes #456 -->
