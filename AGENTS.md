# Repository Guidelines

## Project Structure

SwiftTestDesign ships one Swift Package Manager library, `TestDesign`. Keep decision table rules, column matching, and verification in `Sources/TestDesign/DecisionTable/`. Put state nodes, transition tables, and their verification in `Sources/TestDesign/StateTransitions/`.

Runtime tests mirror these directories under `Tests/TestDesignTests/`. The DocC catalog lives in `Sources/TestDesign/TestDesign.docc/`. When changing a public API, update its `///` documentation and any affected examples in the catalog or `README.md`.

## Build and Test Commands

Use Swift 6.4 or later. The minimum deployment target on `main` is version 26 across all Apple platforms listed in `Package.swift`. Run these commands from the repository root.

- `swift build` compiles the library in debug mode.
- `swift test` builds and runs the Swift Testing suite.
- `swift test --filter VerifyTransitionsTests` runs the transition verification tests.

## Coding Style and Naming

Use four spaces per indentation level. The repository has no formatter or linter configuration, so match the surrounding Swift code. Use UpperCamelCase for types such as `DecisionTable` and lowerCamelCase for functions, properties, and macros such as `#verifyRules`. Preserve the `perform:` and `expect:` argument labels across related overloads.

## Testing Guidelines

Import `Testing` and `TestDesign` to exercise the public API. Name suite types and files `<Feature>Tests`. Give each `@Test` function a name that describes the expected behavior, such as `invalidRulesFailBeforePreparingAnySubject`. Use `#expect` for assertions and `try #require` when later steps depend on the result.

The project sets no minimum coverage percentage. For decision table changes, test missing and overlapping rules and verify that validation precedes execution. For transition changes, check that the source is verified before sending the event and the destination afterward, including the async path when affected. Exercise both explicit rules and omitted cells.

When changing rule types or table builders, run `swift build`, then use this command to verify the `// expected-error` annotations in the compiler fixtures.

```sh
swiftc -typecheck -whole-module-optimization \
  -Xfrontend -verify -Xfrontend -verify-ignore-unrelated \
  -I .build/debug -I .build/debug/Modules Tests/CompileChecks/*.swift
```

## Commits and Pull Requests

Write commit subjects in the English imperative, following the history, for example `Raise the minimum iOS and macOS versions to 26`. In a pull request, explain the behavior change, identify any public API or platform impact, and list the checks you ran. Link a related issue when available.

## Agent Communication

日本語で簡潔かつ丁寧に回答してください。
