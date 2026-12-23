# Working on Equatable

Equatable is a Swift package that generates equality for structs and matching
hashing code for types that declare `Hashable`. A change to the macro can affect
both the source clients compile and the behavior they see at runtime.

## Find the right target

| Location | Responsibility |
| --- | --- |
| [Sources/Equatable](Sources/Equatable) | Public macro declarations, comparison APIs, and helpers called by generated code. |
| [Sources/EquatableMacros](Sources/EquatableMacros) | Compiler plugin, syntax analysis, diagnostics, and code generation. |
| [Sources/EquatableClient](Sources/EquatableClient) | Executable examples that exercise the public API. |
| [Tests](Tests) | Swift Testing suites for expansion, diagnostics, and runtime behavior. |

Start with the relevant example in [README.md](README.md). Trace the declaration
through its `#externalMacro` binding to the implementation. For a new macro,
register its implementation in `EquatablePlugin.swift` and check the macro
registrations used by the expansion tests.

Generated code runs in the importing module. Keep helpers it calls accessible
to clients. Review changes to public overloads even when their names start
with an underscore. Existing expansions may depend on their signatures.

## Build and test

Run Swift Package Manager commands from the repository root.

```sh
swift --version
swift build
swift test --parallel
```

These are the common checks in the [Linux](.github/workflows/swift-linux-build.yml)
and [macOS](.github/workflows/swift-macos-build.yml) workflows.
For a focused iteration, select a suite by name, for example
`swift test --filter EquatableComparisonDiagnosticTests`.

- Run the full suite after changing shared property analysis or generated code.
- For release-specific issues, reproduce the macOS check with
  `swift test -c release --parallel`.
- Use `swift run EquatableClient` to exercise the executable examples.
  Check platform guards before relying on an Apple framework example on Linux.
- If the compiler fails before tests start, report the toolchain version,
  failing command, and first relevant diagnostic.

## Compatibility and style

[Package.swift](Package.swift) declares Swift tools 6.0. The repository's
[.swift-version](.swift-version) says 5.10, which is too old for this manifest.
Check the active toolchain before debugging package resolution. Treat changes
to version pins or deployment targets as separate compatibility decisions.

- Preserve language version guards, including `#if swift(>=6.2)` for
  `Isolation.main`. Check both the declaration and the emitted conformance.
- Keep the library usable on Linux. Confine framework-specific examples
  to code paths that can import those frameworks.
- When changing targets, source layout, or dependencies, check
  [BUILD.bazel](BUILD.bazel) and [MODULE.bazel](MODULE.bazel) alongside SwiftPM.
  The Bazel library and compiler plugin use separate source globs.
- Follow the surrounding Swift style, including four-space indentation.
  Consult [.swiftformat](.swiftformat) and [.swiftlint.yml](.swiftlint.yml).
  Both files are marked as managed. Put project-specific lint overrides
  in [.swiftlint_refinement.yml](.swiftlint_refinement.yml).
- Keep formatting changes local to the code being edited. Prefer a narrow
  suppression with a reason when a lint exception is necessary.

## Changing macro behavior

Start in `EquatableMacro.swift` for expansion and `EquatableProperty.swift`
for property behavior. The files under
[Extensions/EquatableMacro](Sources/EquatableMacros/Extensions/EquatableMacro)
separate equality, hashing, isolation, diagnostics, and comparison ordering.

### Property selection and comparison

- Distinguish stored instance properties from static and computed properties.
  Check bindings with explicit types and those with inferred types.
- Preserve exclusions for supported SwiftUI wrappers and
  `@EquatableIgnored`. Check the case where every property is excluded.
- Keep closure handling explicit. `@EquatableIgnoredUnsafeClosure` is a
  promise that changes to the closure do not affect observable behavior.
- Keep comparison ordering deterministic. Verify short-circuit behavior
  when changing the priority of IDs or inexpensive comparisons.
- Use the overloads in [Comparison.swift](Sources/Equatable/Comparison.swift)
  for default comparisons. The compiler resolves `_$isEqual` using type
  information that the syntax tree alone cannot provide.
- Test two distinct class instances with equal contents. An `Equatable`
  class uses its equality implementation by default. Other classes use
  identity. Include optional values when changing these overloads.
- For `@EquatableCompared`, trace the selected strategy through both
  comparison and hashing. Check interactions with exclusion markers.

### Equality and hashing

Equal values must feed the same components to the hasher in the same order.
For example, if two users compare equal by ID, a difference in display name
must not change their hash. Review `EquatableMacro+Equatable.swift` and
`EquatableMacro+Hashable.swift` together when changing this behavior.

- Keep ignored properties out of both operations.
- Use identity hashing only when equality uses identity. A class with
  value equality but no `Hashable` conformance contributes no hash component
  through the default helper.
- Apply isolation consistently to equality and hashing. Check generated
  access levels and actor annotations from a client's perspective.

### Diagnostics

- Anchor errors to the offending declaration or attribute. Preserve useful
  source locations and fix-its when changing the syntax being inspected.
- Check `@_EquatableCheck` generation in `EquatableMacro+Properties.swift`.
  Tuples and metatypes have dedicated comparison overloads. A missing
  check attribute alone does not mean a property was skipped.
- For a custom comparison, verify that the generated expression type-checks
  in a client. Expansion tests alone cannot establish this.

## Before submitting

- Add DocC comments for public interfaces. Update the README and client
  examples when usage changes.
- Review the diff for unrelated formatting, dependency pins, and generated
  artifacts. Preserve existing work in the checkout.
- Follow the [pull request template](.github/pull_request_template.md).
  Explain the motivation, summarize the behavior change, and list checks
  run, results, and any checks that could not run.
