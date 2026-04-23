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

## Limitations — Virtualised Guests

Benchmarking storage from inside a virtual machine is a well-known source of
misleading numbers. `Invoke-DiskBenchmark` hardcodes diskspd's `-Sh` flag
(`FILE_FLAG_NO_BUFFERING | FILE_FLAG_WRITE_THROUGH`), but this **only disables
the guest Windows cache manager**. It has no effect on caching layers below the
guest kernel. Do not assume `-Sh` gives you a clean, end-to-end measurement of
the physical media when the workload is running inside a VM.

### What `-Sh` actually bypasses

- Guest-side NTFS cache manager and lazy writer — yes.
- Hypervisor host page cache, QEMU `cache=writeback`, RBD client cache, Ceph
  OSD BlueStore caches, array controller caches, SSD DRAM caches — **no**.

### Hyper-V on Windows hosts

The host opens the backing `.vhdx` through the host's NTFS / cache manager.

- If the test file fits in host RAM, reads are served from the host file
  cache, not the physical disk.
- Typical symptom: guest sequential read numbers that exceed the host's own
  measured throughput, and strong asymmetry between read (cached) and write
  (write-through) results.
- Mitigation: size the diskspd test file larger than the host's free RAM via
  `-TestSizeGB`. Side effect: dynamic VHDX files will grow and must be
  reclaimed afterwards with `Optimize-Volume -ReTrim` inside the guest and/or
  `Optimize-VHD -Mode Full` on the host while the VM is offline.

### Proxmox / KVM with Ceph (RBD or CephFS-backed images)

This stack has **more** cache layers, not fewer. Each must be considered:

| Layer | Where it lives | How to neutralise |
|---|---|---|
| QEMU `cache=` mode | Per-disk VM option | Use `cache=none` or `cache=directsync`. `writeback` (Proxmox default for many storage types) caches reads in host RAM exactly like Hyper-V. `writethrough` still reads from host page cache. `unsafe` is for throwaway tests only. |
| QEMU `aio=` mode | Per-disk VM option | Does not cache, but affects latency shape (`threads`, `native`, `io_uring`). Mentioned so you don't misattribute differences. |
| RBD client cache | Userspace, inside the QEMU process | Disable per-image with `:rbd_cache=false` in the image string, or globally via Ceph config (`rbd_cache = false`, `rbd_cache_writethrough_until_flush = false`). Enabled by default on many Proxmox installs. |
| Ceph OSD BlueStore caches | Ceph OSD daemons | `bluestore_cache_*` knobs. Legitimate part of the storage system; normally should not be bypassed. Be aware that repeated reads of the same object can hit them. |
| CephFS kernel client page cache + MDS caps | Host kernel, if disks are files on a CephFS mount | Another layer on top of everything above. Prefer RBD block devices over CephFS-hosted qcow2/raw for benchmarking. |
| Guest virtio cache | `virtio-blk` / `virtio-scsi` | Honours QEMU `cache=` setting. No additional guest-visible knob beyond `-Sh`. |

Recommended Proxmox-side settings for a meaningful benchmark:

- VM disk options: `cache=none` (or `directsync`), `discard=on`, `iothread=1`.
- For RBD-backed disks: ensure `rbd_cache = false` for the benchmark run, or
  accept that you are deliberately measuring the cached path.
- Use a test file that exceeds the sum of: host page cache budget + RBD client
  cache + any OSD cache you want to defeat. In practice that means **tens of
  GiB per VM** on a Ceph cluster with generous RAM.

### Thin-provisioned / copy-on-write storage growth

Writing a large test file will inflate any of the following:

- Dynamic VHDX on Hyper-V
- qcow2, thin-LVM, or thin-ZFS volumes on Proxmox
- RBD images (sparse, but still consume cluster capacity until trimmed)

Reclamation steps:

- **Hyper-V**: `Optimize-Volume -ReTrim` in the guest, then
  `Optimize-VHD -Mode Full` on the host with the VM offline.
- **Proxmox + RBD (`discard=on`)**: `fstrim -av` in the guest propagates unmap
  to Ceph; verify with `rbd du`.
- **Proxmox + qcow2**: `fstrim -av` in the guest, then either
  `qemu-img convert` the image or rely on online `discard` with
  `detect-zeroes=unmap`.

### How to sanity-check your results

- Always benchmark the host's underlying storage first and treat its numbers
  as an upper bound for anything measured inside a VM.
- If the aggregate guest throughput (sum across concurrent VMs) exceeds the
  host's measured throughput, caching is in play somewhere.
- If guest read throughput is more than ~2–3× guest write throughput on
  SSD/NVMe-backed storage, suspect read-side caching above the media.
- For Ceph, also check `ceph osd perf` and run `rados bench` from a host to
  establish the cluster-side ceiling independently of any VM.

### Optional pre-flight cache-sanity warning

`Invoke-DiskBenchmark` accepts a `-StrictCache` switch together with
`-HostRamGB`. When both are supplied, the cmdlet emits a warning before the
run starts if `TestSizeGB × targetCount` is smaller than `HostRamGB`, which is
the regime where host-side caching most commonly distorts results. This is
purely advisory; defaults and existing parameter semantics are unchanged.

```powershell
# Flag likely-cached runs on a 128 GiB host before they start
Invoke-DiskBenchmark -ComputerName vm01,vm02,vm03 -TestSizeGB 8 `
    -StrictCache -HostRamGB 128
```

## License

MIT. Microsoft DiskSpd is itself MIT-licensed; this module redistributes/downloads the
official binary from the upstream GitHub release.
