# VMFleet — Reusable Pieces for PSDiskSpd

Source: https://github.com/microsoft/diskspd/tree/master/Frameworks/VMFleet (MIT)
Key files: `Profile.psm1` (profile definitions + `Get-FleetProfileXml`), `VMFleet.psm1` (result parsing).

## Worth Adopting
1. **Reference profiles** (Profile.psm1): `Peak`, `General`, `VDI`, `SQL` as DiskSpd `<Profile>` XML — more realistic than CDM's 4 patterns. `General` uses `<Distribution>` (95/5 hot/cold ranges). `SQL` combines OLTP+log targets.
2. **XML result parser `ReduceDISKSPDResultToRowResult`**:
   - Sum `ReadCount`/`WriteCount`/`ReadBytes`/`WriteBytes` across `Results/TimeSpan/Thread/Target`, divide by `TestTimeSeconds`.
   - Percentiles at `Results/TimeSpan/Latency/Bucket[50|90|99]/(Read|Write)Milliseconds`.
   - Averages at `Results/TimeSpan/Latency/Average(Read|Write)Milliseconds`.
3. **Row→summary `ReduceRowResultToSummary`**:
   - `*IOPS`, `*BW` → summed.
   - Latency `Average*Milliseconds` → **sumproduct with matching IOPS**, then divided by total IOPS. A plain mean of latencies is mathematically wrong when aggregating weighted targets.
4. **`Convert-FleetXmlToString`** — clean XML serialization via `XmlTextWriter` + `StringWriter`, no BOM, indented.
5. **`-ProfileXml` / `-ProfilePath` input** — letting callers supply a raw DiskSpd XML is the biggest extensibility win; `diskspd -X profile.xml` supports multi-target/multi-timespan natively.
6. **Binary acquisition** confirmed: `https://aka.ms/getdiskspd`, force `[Net.SecurityProtocolType]::Tls12`, pick `$env:PROCESSOR_ARCHITECTURE` subfolder.

## Not Relevant
Cluster orchestration, Azure Arc, VM lifecycle, QoS sweeps, polynomial fit, cache-warmup heuristics. VMFleet is an S2D cluster harness; PSDiskSpd is a single/remote-host wrapper.

## License
MIT — reusable with attribution (keep Microsoft copyright in adapted files).