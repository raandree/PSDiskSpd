# Project Brief — PSDiskSpd

## Purpose
PowerShell module wrapping Microsoft DiskSpd to provide CrystalDiskMark-equivalent
storage benchmarking with a native PowerShell experience.

## Core Requirements
- Wrap the `diskspd.exe` binary with strongly-typed PowerShell cmdlets.
- Ship CrystalDiskMark-equivalent benchmark profiles (SEQ1M Q8T1, SEQ1M Q1T1, RND4K Q32T1, RND4K Q1T1).
- Support local and remote execution (via PSSession).
- Emit structured result objects (`PSDiskSpd.BenchmarkResult`, `PSDiskSpd.BenchmarkSummary`).
- Provide formatted table output via `.format.ps1xml`.
- Export results to CSV and HTML reports.
- Be packaged as a Sampler-based module with CI-ready build, tests, and versioning.

## Scope
- In scope: benchmarking profiles, result objects, report export, remote execution, binary acquisition helper.
- Out of scope: GUI, non-Windows platforms, kernel-level instrumentation, custom DiskSpd forks.

## Success Criteria
- `Invoke-DiskBenchmark -Drive X` runs a full CDM-style benchmark and returns summary objects.
- Module builds cleanly via Sampler (`.\build.ps1 -Tasks build,test`).
- Unit + integration Pester 5 tests pass.
- HTML/CSV report export is functional.

## Public API (5 exported functions)
- `Invoke-DiskBenchmark`
- `Get-DiskSpdBinary`
- `Get-DiskSpdProfile`
- `Measure-DiskBenchmark`
- `Export-DiskBenchmarkReport`