# PSDiskSpd

Thin PowerShell wrapper around [Microsoft DiskSpd](https://github.com/microsoft/diskspd)
that reproduces CrystalDiskMark's four standard benchmark profiles and aggregates the
results across local and remote machines.

## Features

- CrystalDiskMark-equivalent profiles: **SEQ1M Q8T1**, **SEQ1M Q1T1**, **RND4K Q32T1**, **RND4K Q1T1**
- Runs **locally** (no WinRM needed) or across a **list of VMs** in parallel via PowerShell Remoting
- Auto-downloads the latest `diskspd.exe` from GitHub and caches it under `%LOCALAPPDATA%\DiskSpdBench`
- Ships the binary into remote sessions - no file-copy/SMB prerequisite on targets
- Emits structured `PSDiskSpd.BenchmarkResult` objects with custom table views
- Aggregates min/avg/max via `Measure-DiskBenchmark`
- Exports to CSV and HTML via `Export-DiskBenchmarkReport`

## Public commands

| Command | Purpose |
|---|---|
| `Invoke-DiskBenchmark` | Runs the full benchmark matrix locally or remotely |
| `Get-DiskSpdBinary` | Resolves or downloads `diskspd.exe` |
| `Get-DiskSpdProfile` | Returns the built-in profile definitions |
| `Measure-DiskBenchmark` | Aggregates result objects into a summary |
| `Export-DiskBenchmarkReport` | Writes CSV + optional HTML report |

## Quick start

```powershell
# Local, benchmark D: drive
Invoke-DiskBenchmark -Drive D

# Local, full report
Invoke-DiskBenchmark -Drive D | Export-DiskBenchmarkReport -OutputFolder C:\Reports -Html

# Remote, parallel across VMs
Invoke-DiskBenchmark -ComputerName vm01,vm02 -TestPath C:\Temp\diskspd.dat

# Summary only
Invoke-DiskBenchmark -Drive D | Measure-DiskBenchmark
```

## Requirements

- PowerShell 5.1 or later
- **Local runs**: elevated session recommended (DiskSpd's `-Sh` unbuffered I/O requires admin)
- **Remote runs**: WinRM enabled on targets, admin credentials

## Build

This module uses the [Sampler](https://github.com/gaelcolas/Sampler) build framework.

```powershell
./build.ps1 -ResolveDependency -Tasks build
./build.ps1 -Tasks test
```

## License

MIT. Microsoft DiskSpd is itself MIT-licensed; this module redistributes/downloads the
official binary from the upstream GitHub release.