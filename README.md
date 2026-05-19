# mutate4dart

`mutate4dart` is a standalone mutation-testing tool for Dart projects, ported from `mutate4java`.

It targets one Dart source file at a time, discovers mutation sites in that file, runs the owning Dart package's tests, and reports which mutants were killed, survived, timed out, or were skipped because the target line was uncovered.

It also supports differential mutation through an embedded manifest comment at the end of the source file. When a manifest is present, `mutate4dart` can skip unchanged declaration scopes instead of rerunning the entire file.

## What It Does

For a requested Dart source file, `mutate4dart`:

- runs the owning package's tests with `dart test --coverage` enabled
- fails fast if the unmodified baseline is red
- discovers supported mutation sites from the Dart AST (via `package:analyzer`)
- fingerprints declaration scopes for differential mutation
- filters out uncovered mutation sites using the coverage report
- applies each covered mutation
- reruns `dart test` for each mutant
- prints a differential diagnostics block before running workers
- reports killed and survived mutants in source order
- writes an embedded manifest footer after successful clean runs

Mutation runs can be isolated across multiple worker copies of the package so parallel mutants do not overwrite each other.

## Usage

```bash
# Mutate one Dart source file
dart run mutate4dart lib/foo.dart

# Print a mutation-site scan without running tests
dart run mutate4dart lib/foo.dart --scan

# Write or refresh the embedded manifest without running tests
dart run mutate4dart lib/foo.dart --update-manifest

# Reuse existing coverage data instead of refreshing it
dart run mutate4dart lib/foo.dart --reuse-coverage

# Restrict mutation to specific lines
dart run mutate4dart lib/foo.dart --lines 12,18

# Mutate only scopes changed since the embedded manifest
dart run mutate4dart lib/foo.dart --since-last-run

# Ignore the embedded manifest and mutate all covered sites
dart run mutate4dart lib/foo.dart --mutate-all

# Warn when the selected mutation count is large
dart run mutate4dart lib/foo.dart --mutation-warning 50

# Limit parallel worker count
dart run mutate4dart lib/foo.dart --max-workers 4

# Adjust the mutant timeout multiplier
dart run mutate4dart lib/foo.dart --timeout-factor 15

# Override the test command
dart run mutate4dart lib/foo.dart --test-command "dart test --concurrency=1"

# Print live worker progress
dart run mutate4dart lib/foo.dart --verbose

# Show usage
dart run mutate4dart --help
```

## Coverage

`mutate4dart` runs `dart test --coverage=coverage/mutate4dart -x no-mutate` during the baseline pass and parses the per-isolate JSON hitmaps emitted by the Dart VM. Lines that recorded zero hits are treated as uncovered.

When `--reuse-coverage` is supplied the tool reuses the previously written `coverage/mutate4dart` directory and prints a warning, because the classification may be stale.

When `--test-command` is set the tool does not wrap the command in coverage instrumentation. In that mode every mutation site is treated as covered.

## Default Test Command

The default command is `dart test -x no-mutate`. The `-x no-mutate` argument excludes tests tagged with `@Tags(['no-mutate'])` from baseline and mutant runs. Use `--test-command` if your project needs a different test selection strategy.

## Current Mutation Set

- boolean literals: `true` ↔ `false`
- equality and comparison: `==`, `!=`, `<`, `<=`, `>`, `>=`
- arithmetic: `+` ↔ `-`, `*` ↔ `/`
- conditional boolean operators: `&&` ↔ `||`
- unary operators: `!expr` → `expr`, `-expr` → `expr`
- integer literals: `0` ↔ `1`
- reference-valued rvalues: replace with `null`

Mutation discovery is AST-based, so string literals, comments, generic type arguments, and similar syntactic noise are not treated as mutation sites.

## Parallel Workers

When `--max-workers` is greater than `1`, `mutate4dart` creates isolated worker copies of the owning package under:

```text
.dart_tool/mutate4dart/workers/run-<uuid>/worker-N/
```

Each worker owns its own copied package tree, mutates only files inside that private copy, runs `dart test` inside its own workspace, and restores the mutated file before taking the next job. `.dart_tool`, `build`, and `coverage` are excluded from the copy.

## Embedded Manifest

On successful clean runs, `mutate4dart` writes an embedded footer comment at the end of the source file. The manifest records the module hash, scope ids, scope kinds, start/end lines, and scope semantic hashes. It is stripped before source analysis, so it does not perturb mutation-site positions or scope hashing.

With no explicit selection flags:

- if no manifest exists, `mutate4dart` mutates all covered sites
- if a manifest exists and the module hash is unchanged, it runs zero mutations
- if a manifest exists and the module hash changed, it mutates only sites inside changed scopes

`--update-manifest` is the manual version of the write step. It refreshes the embedded manifest from the current source analysis even if the project tests are red, because it does not run them.

## Exit Codes

- `0`: success (all executed mutants killed, no mutants needed execution, scan succeeded, or manifest update succeeded)
- `1`: command-line usage error
- `2`: baseline tests failed
- `3`: at least one mutant survived

## Build

```bash
dart pub get
dart analyze
dart test
```
