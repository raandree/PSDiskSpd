# Active Context — PSDiskSpd

> Index file. Keep under 200 lines. Link to topic files for deep detail.

## Current Focus
Frameworks-derived enrichment of the DiskSpd XML pipeline is **complete**:
rich per-operation result objects, latency percentiles, CPU utilisation, and
IOPS-weighted summary aggregation are implemented and covered by unit tests.

## Recent Changes (this session)
- Extracted `Private/ConvertFrom-DiskSpdXml.ps1` — a pure, testable parser for
  DiskSpd `-Rxml` output. Produces `PSDiskSpd.BenchmarkResult` enriched with:
  - Read/Write byte and IO counters (TotalBytes/TotalIOs, Read/WriteMBps, Read/WriteIOPS)
  - Average latency per-op (AvgRead/WriteLatencyMs) and overall (AvgLatencyMs)
  - Percentile histogram (P50/P90/P95/P99/P999) for both Read and Write
  - CPU utilisation averages (Usage/User/Kernel/Idle percent)
- Refactored `Private/Invoke-DiskSpdRun.ps1` to delegate parsing to the new
  helper and accept `-WarmupSeconds`, `-CooldownSeconds`, `-Precondition`.
- Public `Invoke-DiskBenchmark` exposes `-WarmupSeconds`, `-CooldownSeconds`,
  `-Precondition` and ships the converter source into remote runspaces.
- `Measure-DiskBenchmark` switched to **IOPS-weighted average latency**
  (VMFleet `ReduceRowResultToSummary` pattern) and now reports MaxP95Ms /
  MaxP99Ms worst-case percentiles across machines.
- `PSDiskSpd.format.ps1xml` default table views now include AvgLat/P95/P99/CPU
  columns for BenchmarkResult and AvgLat/P95/P99 for BenchmarkSummary.
- Added `tests/Unit/Private/Fixtures/diskspd-read.xml` + 7 new parser tests
  covering aggregation, percentiles, CPU, error handling, preamble tolerance.
- Updated `Measure-DiskBenchmark` tests for the new weighted-latency and
  percentile-propagation semantics.

## Baseline State
```
Tests Passed: 83, Failed: 0, Skipped: 0
Build succeeded. 15 tasks, 0 errors, 0 warnings
```

## Active Decisions
- Built-module tests (import from `output/module/PSDiskSpd/<ver>`), not source.
- Build invoked as `pwsh -NoProfile -Command ".\build.ps1 -Tasks build,test"`.
- File encoding for `source/` and `tests/` must be **UTF-8 with BOM** —
  Sampler's QA tests reject BOM-less files. Use `Set-Content -Encoding utf8BOM`.
- XML parser is reachable from tests via `& (Get-Module PSDiskSpd) { ... }`
  (internal-scope invocation) since it is not exported.
- Private XML fixture lives under `tests/Unit/Private/Fixtures/` and is loaded
  at `BeforeAll` time — avoids nested here-strings in test files.
- Converter source is shipped into remote runspaces alongside worker source so
  parallel `Invoke-Command` runs reconstitute the full helper graph.
- `Get-DiskSpdProfile` still returns the four CrystalDiskMark profiles. XML
  profile templates for Peak/General/VDI/SQL are staged under
  `source/XmlProfiles/` but not yet wired into a `-ProfileXml`/`-ProfilePath`
  public parameter — that is the next logical enhancement.

## Known Gotchas
- pwsh `Set-Content -Encoding UTF8` writes **no BOM** in PS 7.x. Use `utf8BOM`
  for source/test files, or Sampler's QA "missing BOM" test fails.
- Sampler's test harness surfaces many `Cannot find a variable` noise lines
  from `Set-SamplerTaskVariable`; these are non-fatal.

## Open Questions
- Wire `Invoke-DiskBenchmark -ProfileXml`/`-ProfilePath` to accept raw DiskSpd
  profile XML (the biggest remaining extensibility win from VMFleet).
- Optional `about_PSDiskSpd.help.txt` and PlatyPS docs.