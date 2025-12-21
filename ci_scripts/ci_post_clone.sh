#!/bin/bash

# ci_post_clone.sh
# Runs after Xcode Cloud clones the repository
# Use this for any setup needed before building

set -e

echo "=== Post Clone Setup ==="

# Print environment info for debugging
echo "CI_WORKSPACE: $CI_WORKSPACE"
echo "CI_XCODE_PROJECT: $CI_XCODE_PROJECT"
echo "CI_XCODE_SCHEME: $CI_XCODE_SCHEME"
echo "CI_BRANCH: $CI_BRANCH"
echo "CI_COMMIT: $CI_COMMIT"

# Resolve Swift Package dependencies
echo "=== Resolving Swift Package dependencies ==="
cd "$CI_WORKSPACE"
xcodebuild -resolvePackageDependencies \
    -workspace Agora.xcworkspace \
    -scheme Agora \
    -clonedSourcePackagesDirPath "$CI_DERIVED_DATA_PATH/SourcePackages"

echo "=== Post Clone Complete ==="
