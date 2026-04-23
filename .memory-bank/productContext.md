# Product Context — PSDiskSpd

## Why This Exists
CrystalDiskMark is the de-facto standard for consumer SSD/HDD benchmarking on Windows,
but it is GUI-only, single-host, and not automatable. Microsoft DiskSpd is the underlying
engine used by many storage teams, but its CLI is verbose and its output is raw text/XML
that is tedious to parse and compare.

PSDiskSpd bridges that gap: CrystalDiskMark's well-known result shape, driven from
PowerShell, suitable for lab automation, CI storage regression testing, and remote
fleet benchmarking.

## Problems It Solves
- Automating storage benchmarks across many hosts without GUI interaction.
- Producing comparable, structured results (objects, not log scraping).
- Generating shareable HTML/CSV reports from benchmark runs.
- Providing named profiles so users do not have to memorize DiskSpd flags.

## Target Users
- Windows/Hyper-V lab operators benchmarking VM storage.
- Storage engineers validating array performance.
- Build/CI pipelines that must detect storage regressions.

## UX Goals
- Single-command happy path: `Invoke-DiskBenchmark -Drive V`.
- Object pipeline friendly: results composable with `Where-Object`, `Sort-Object`, `Export-Csv`.
- Default table formatting must be readable without extra formatting cmdlets.
- Remote execution must be as simple as adding `-ComputerName`.