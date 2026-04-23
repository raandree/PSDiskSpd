# Progress — PSDiskSpd

## What Works
- Sampler module scaffold; clean `build,test` (83 tests, 0 failures, 0 errors, 0 warnings).
- All 5 public functions + 4 private helpers implemented & exported.
- Rich result object: MBps, IOPS, Read/Write splits, AvgLatencyMs, P50/P90/P95/P99/P999
  for Read and Write, CPU Usage/User/Kernel/Idle %.
- `Measure-DiskBenchmark` uses IOPS-weighted average latency (VMFleet pattern).
- `-WarmupSeconds`, `-CooldownSeconds`, `-Precondition` support for steady-state SSD tests.
- XML profile templates (Peak/General/VDI/SQL) staged under `source/XmlProfiles/`.
- Format views display AvgLat / P95 / P99 / CPU% columns by default.
- Remote (WinRM) runs ship both worker and converter source into the remote runspace.
- Live smoke test on drive V: previously validated end-to-end.
- Comment-based help on all public functions; QA tests pass.

## What's Left
- [ ] Public `-ProfileXml` / `-ProfilePath` parameter on `Invoke-DiskBenchmark`
      (expose the native DiskSpd `-X` profile mode, using the staged XML templates).
- [ ] Public `-ProfileSet` (`CDM` | `Peak` | `General` | `VDI` | `SQL`) selector
      switching `Get-DiskSpdProfileDefinition` to VMFleet-style XML profiles.
- [ ] Optional `source/en-US/about_PSDiskSpd.help.txt`.
- [ ] Optional PlatyPS markdown docs under `docs/`.
- [ ] Consider CHANGELOG `## Unreleased` entry for the new rich result fields
      once a release is cut (keepachangelog format).

## Known Issues
- None currently blocking. Code coverage gate is disabled (threshold 0) — most
  remaining untested lines are inside `Invoke-DiskSpdRun` which requires a real
  diskspd.exe and physical drive; covered by the Integration test tag.

## Decision Evolution
- **Sampler vs hand-rolled**: Sampler chosen for CI/convention alignment.
- **Built-module tests vs source-file tests**: tests import the built artifact.
- **`Invoke-Expression` → `[ScriptBlock]::Create()`**: injection hardening.
- **Text-scraping → XML parsing of `-Rxml`**: enables per-op splits, percentiles, CPU.
- **Arithmetic mean → IOPS-weighted mean for aggregate latency**: mathematically
  correct when aggregating across machines (VMFleet ReduceRowResultToSummary).
- **Parser extracted to its own function**: enables fixture-based unit tests
  without invoking diskspd.exe.