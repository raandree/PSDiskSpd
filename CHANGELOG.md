# Changelog for PSDiskSpd

The format is based on and uses the types of changes according to [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- Initial release.
- `Invoke-DiskBenchmark` running the four CrystalDiskMark-equivalent profiles
  (`SEQ1M Q8T1`, `SEQ1M Q1T1`, `RND4K Q32T1`, `RND4K Q1T1`) locally or against
  one or more remote machines in parallel via PowerShell Remoting.
- `Get-DiskSpdBinary` resolving or downloading the official Microsoft DiskSpd
  release and caching it under `%LOCALAPPDATA%\DiskSpdBench`.
- `Get-DiskSpdProfile` returning the built-in profile definitions.
- `Measure-DiskBenchmark` aggregating results (min/avg/max across machines).
- `Export-DiskBenchmarkReport` writing CSV and optional HTML reports.
- Pre-flight drive validation (existence and free-space check) before any run.
- Custom format view (`PSDiskSpd.format.ps1xml`) for the two result types.

### Fixed

- `Invoke-DiskBenchmark` now returns results when invoked remotely; DiskSpd
  stderr warnings no longer abort the run under callers with
  `$ErrorActionPreference = 'Stop'`.

