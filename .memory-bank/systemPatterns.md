# System Patterns — PSDiskSpd

## Architecture
Classic layered PowerShell module:

```
Public/  (user-facing cmdlets)
   |
   v
Private/ (helpers: profile defs, target validation, DiskSpd invocation)
   |
   v
diskspd.exe (external binary, discovered/downloaded by Get-DiskSpdBinary)
```

## Key Patterns
- **Profile Definition Pattern**: `Get-DiskSpdProfileDefinition` returns an in-memory
  hashtable of named benchmark profiles. `Get-DiskSpdProfile` is the public surface.
- **Result Typing**: Emitted objects use `PSTypeName` (`PSDiskSpd.BenchmarkResult`,
  `PSDiskSpd.BenchmarkSummary`) so `.format.ps1xml` can drive default display.
- **Safe Command Construction**: All dynamic DiskSpd argument assembly uses
  `[ScriptBlock]::Create(...)` — never `Invoke-Expression`.
- **Remote Execution**: `Invoke-DiskBenchmark -ComputerName` delegates to `Invoke-Command`
  with the module made available to the remote session.

## Build System
- **Sampler** 0.119.1 drives the build via `build.yaml` + `InvokeBuild`.
- **ModuleBuilder** concatenates `source/Public` + `source/Private` into a single built
  module under `output/module/PSDiskSpd/<version>/`.
- **GitVersion** computes the version; `build.yaml` contains the pipeline.
- **Pester 5.7.1** runs all tests; tests import the *built* module, not source.

## Test Layout
```
tests/
   Unit/
      Public/    (one .Tests.ps1 per public function)
      Private/   (stub tests for private helpers)
   Integration/  (end-to-end module behavior)
   QA/           (module-wide QA: help, changelog, analyzer, etc.)
```

## Conventions
- All functions use `[CmdletBinding()]` and `[OutputType()]`.
- Comment-based help required: `.SYNOPSIS`, `.DESCRIPTION`, `.EXAMPLE`, `.PARAMETER` per param.
- No `Invoke-Expression`. Ever.
- No direct manipulation of `$global:` state.