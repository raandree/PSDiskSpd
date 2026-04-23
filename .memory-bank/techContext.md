# Tech Context — PSDiskSpd

## Stack
- **Language**: PowerShell 5.1 compatible; developed against pwsh 7.5.5.
- **Module framework**: Sampler 0.119.1 (scaffold + build tasks).
- **Build engine**: InvokeBuild (via Sampler).
- **Packaging**: ModuleBuilder (concatenates source files).
- **Testing**: Pester 5.7.1.
- **Static analysis**: PSScriptAnalyzer (via Sampler QA task).
- **Versioning**: GitVersion.
- **External binary**: Microsoft DiskSpd (`diskspd.exe`).

## Host Environment
- Dev machine: `HyperVHost`, Windows 11, 48-core.
- PowerShell hosts available: Windows PowerShell 5.1 and pwsh 7.5.5.

## Key Paths
| Purpose | Path |
|---|---|
| Project root | `C:\Users\install\Scripts\PSDiskSpd\` |
| Source | `source/` |
| Built module | `output/module/PSDiskSpd/0.1.0/PSDiskSpd.psd1` |
| Required modules cache | `output/RequiredModules/` |
| Sampler install | `output/RequiredModules/Sampler/0.119.1/` |
| QA template (Plaster) | `output/RequiredModules/Sampler/0.119.1/Templates/Sampler/module.tests.ps1.template` |

## Build / Test Commands
```powershell
# Full build + test
pwsh -NoProfile -Command ".\build.ps1 -Tasks build,test"

# Tests only with custom path + coverage override
pwsh -NoProfile -Command ".\build.ps1 -Tasks test -PesterPath 'tests/Integration' -CodeCoverageThreshold 0"

# Dependency resolution (first run)
.\Resolve-Dependency.ps1
```

## Constraints
- Must remain PowerShell 5.1 compatible (no `ternary ?:`, no `??`, no `pwsh`-only features in source).
- Module must function offline once `diskspd.exe` is present; no hard runtime internet dependency.
- No destructive disk writes to system volumes — target validation must reject `C:\` by default.

## Dependencies (RequiredModules.psd1 — build-time only)
- Sampler, ModuleBuilder, InvokeBuild, Pester, PSScriptAnalyzer, ChangelogManagement, GitVersion (tool).

## Runtime Dependencies
- None in the PowerShell sense. External binary `diskspd.exe` acquired via `Get-DiskSpdBinary`.