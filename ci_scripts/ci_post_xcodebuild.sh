#!/bin/bash

# ci_post_xcodebuild.sh
# Runs after Xcode Cloud finishes building
# Use this for TestFlight release notes and post-build tasks

set -e

echo "=== Post Xcodebuild ==="

# Only generate release notes for archive builds (TestFlight)
if [[ "$CI_XCODEBUILD_ACTION" == "archive" ]]; then
    echo "=== Generating TestFlight Release Notes ==="

    # Get recent commits for release notes
    NOTES_FILE="$CI_APP_STORE_SIGNED_APP_PATH/../WhatToTest.en-US.txt"

    # Generate release notes from recent commits
    cd "$CI_WORKSPACE"

    {
        echo "Build: $CI_BUILD_NUMBER"
        echo "Branch: $CI_BRANCH"
        echo "Commit: ${CI_COMMIT:0:7}"
        echo ""
        echo "Recent changes:"
        git log --oneline -10 --no-merges 2>/dev/null || echo "Unable to fetch commit history"
    } > "$NOTES_FILE"

    echo "Release notes written to: $NOTES_FILE"
    cat "$NOTES_FILE"
fi

echo "=== Post Xcodebuild Complete ==="
