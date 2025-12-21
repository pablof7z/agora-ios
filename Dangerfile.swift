import Danger
import Foundation

let danger = Danger()
let git = danger.git
let github = danger.github

// MARK: - PR Hygiene

// Warn if PR is too large
let bigPRThreshold = 500
let addedLines = git.insertions ?? 0
let removedLines = git.deletions ?? 0
let totalChanges = addedLines + removedLines

if totalChanges > bigPRThreshold {
    warn("This PR has \(totalChanges) line changes. Consider breaking it into smaller PRs for easier review.")
}

// Require PR description
if let body = github.pullRequest.body, body.isEmpty {
    fail("Please provide a PR description.")
}

// MARK: - File Checks

let editedFiles = git.modifiedFiles + git.createdFiles
let swiftFiles = editedFiles.filter { $0.hasSuffix(".swift") }

// Check for large files
for file in swiftFiles {
    guard let content = danger.utils.readFile(file) else { continue }
    let lineCount = content.components(separatedBy: "\n").count

    if lineCount > 500 {
        warn("File `\(file)` has \(lineCount) lines. Consider splitting it up.")
    }
}

// MARK: - Code Quality Checks

for file in swiftFiles {
    guard let content = danger.utils.readFile(file) else { continue }
    let lines = content.components(separatedBy: "\n")

    for (index, line) in lines.enumerated() {
        let lineNumber = index + 1

        // Check for TODOs
        if line.contains("TODO") || line.contains("FIXME") || line.contains("HACK") || line.contains("XXX") {
            fail("TODO/FIXME found at `\(file):\(lineNumber)`. Create an issue instead.")
        }

        // Check for force unwraps
        if line.contains("!") && !line.contains("!=") && !line.contains("\"") {
            let pattern = #"\w+!"#
            if line.range(of: pattern, options: .regularExpression) != nil {
                warn("Potential force unwrap at `\(file):\(lineNumber)`. Consider safe unwrapping.")
            }
        }

        // Check for print statements
        if line.contains("print(") && !line.contains("debugPrint") {
            warn("`print()` statement at `\(file):\(lineNumber)`. Use Logger or os_log instead.")
        }

        // Check for DispatchQueue
        if line.contains("DispatchQueue.main") || line.contains("DispatchQueue.global") {
            warn("DispatchQueue usage at `\(file):\(lineNumber)`. Use async/await and @MainActor instead.")
        }

        // Check for completion handlers
        if line.contains("completionHandler") || line.contains("completion: @escaping") {
            warn("Completion handler at `\(file):\(lineNumber)`. Consider using async/await.")
        }

        // Check for Task in onAppear
        if line.contains(".onAppear") && lines.indices.contains(index + 1) {
            let nextLine = lines[index + 1]
            if nextLine.contains("Task {") || nextLine.contains("Task{") {
                fail("Task in onAppear at `\(file):\(lineNumber)`. Use `.task` modifier instead for proper lifecycle management.")
            }
        }
    }
}

// MARK: - Architecture Checks

for file in swiftFiles {
    let filename = (file as NSString).lastPathComponent

    // Check for ViewModel naming (we use MV, not MVVM)
    if filename.contains("ViewModel") {
        fail("`\(filename)` uses ViewModel pattern. This project uses MV pattern - put view logic in views with @State/@Observable.")
    }

    guard let content = danger.utils.readFile(file) else { continue }

    // Check for Combine usage
    if content.contains("import Combine") {
        warn("`\(file)` imports Combine. Consider using AsyncStream/AsyncSequence instead.")
    }

    // Check for backwards compatibility patterns
    if content.contains("@available(*, deprecated") {
        fail("`\(file)` contains deprecated code. Remove it instead of keeping backwards compatibility.")
    }

    // Check for Enhanced/Legacy class names
    let badPatterns = ["Enhanced", "Legacy", "Wrapper", "Adapter", "Compat"]
    for pattern in badPatterns {
        if content.contains("class \(pattern)") || content.contains("struct \(pattern)") {
            warn("`\(file)` may contain compatibility code (found '\(pattern)'). Modify original code directly instead.")
        }
    }
}

// MARK: - Test Checks

let testFiles = editedFiles.filter { $0.contains("Tests") && $0.hasSuffix(".swift") }

// Encourage tests for new features
if swiftFiles.count > 0 && testFiles.count == 0 {
    let sourceChanges = swiftFiles.filter { !$0.contains("Tests") }
    if sourceChanges.count > 0 {
        warn("No test files were modified. Please add tests for your changes.")
    }
}

// Check test files use Swift Testing
for file in testFiles {
    guard let content = danger.utils.readFile(file) else { continue }

    if content.contains("import XCTest") && !content.contains("import Testing") {
        warn("`\(file)` uses XCTest. Migrate to Swift Testing framework (@Test, #expect).")
    }
}

// MARK: - Summary

message("Changes: +\(addedLines) -\(removedLines) across \(editedFiles.count) files")
