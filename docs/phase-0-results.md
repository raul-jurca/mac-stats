# Phase 0 results: data sources

Measured 9 December 2026 on a MacBook Pro (Mac16,7, Apple M4 Pro, 14 cores, 48 GB) running macOS 27.0.1, unsandboxed, as a normal user.
To reproduce: `cd MonitorCore && swift build -c release && .build/release/monitor-probe` (add `--sensors` to list every temperature sensor, or `--budget 30` to measure the samplers' own cost).

| Data | Source used | Result | Cost per read | Notes |
|---|---|---|---|---|
| Processor (total and per core) | `host_processor_info` | Works | 0.2 ms | |
| Memory | `host_statistics64(HOST_VM_INFO64)` | Works | 0.1 ms | Uses Activity Monitor's formula: app memory + wired + compressed |
| Total network | sysctl `NET_RT_IFLIST2` (64-bit counters) | Works | 0.25 ms | Interface names come from the routing message itself; looking each one up cost 0.6–2.4 ms per tick. Loopback excluded |
| Battery | IOKit power sources, plus the `AppleSmartBattery` cycle count | Works | 1.2 ms | No battery temperature, as expected on macOS 27 |
| Storage | `volumeAvailableCapacityForImportantUsage` | Works | **5–35 ms** | Expensive because it counts purgeable space. Re-read at most every 60 s, and the last value is reused in between. NSURL's cache is dropped before each read: without that, the value froze after the first read on the scheduler's queue |
| Processes | libproc: `proc_listallpids`, `proc_pid_rusage` (v6), `proc_pidinfo` | **Works with limits** | 3–9 ms | 504 of 718 processes readable. The 214 others belong to root or other users and need a privileged helper. The unreadable ones are counted, not hidden |
| Per-process energy | `ri_energy_nj` | Works, not yet verified | (included above) | One busy performance core reads about 7 W. mediaanalysisd at ~100% reads 0.26 W, which fits a process on efficiency cores. Still to check against `sudo powermetrics` |
| Graphics | IOAccelerator `PerformanceStatistics` → `Device Utilization %` | Works (undocumented) | 0.1 ms | |
| Temperature | AppleSMC user client | **Works with limits** (undocumented) | 5 ms with the cap; 49 ms reading every sensor | 254 plausible sensors. GPU (`Tg*`), battery (`TB*T`), storage (`TH*`) and efficiency-core (`Te*`) keys are stable. Per-core performance keys (`Tp*`) are unreliable: the same key reads −4, 0, 3.4 or 45–76 °C from one run to the next |
| Fans | SMC `FNum`, `F<n>Ac/Mn/Mx` | Works (undocumented) | (included above) | 2 fans, 1350–5777 rpm. They read 0 rpm when idle, which is normal for Apple Silicon |
| Per-app network | none | Not tried | | No public API. Deferred past v1, as the plan proposes |

## Sampler cost (no interface yet)

| Scenario | Processor (of one core) | Footprint |
|---|---|---|
| Fast tier (processor, memory, network) every 1 s, for 30 s | 0.25% | 2.1 MB |
| Fast tier plus the process list every 1 s, for 30 s | 1.19% | 3.6 MB |

With the real scheduler and default settings (`monitor-probe --engine 30`, 1 s interval, menu bar showing processor, memory and battery; info bar on its five defaults):

| Section 5 scenario | Processor (of one core) | Footprint | Budget |
|---|---|---|---|
| Menu bar only | 0.018% | 2.3 MB | under 0.5% |
| Window open (processes and sensors running) | 0.52% | 4.4 MB | under 3% |
| Window hidden, with pause | 0.021% | 4.4 MB | under 0.5% |

Later the same day, with the machine busier (755 processes, Spotlight indexing), the "Window open" case measured 1.2% both before and after the review fixes: the process list's cost grows with the number of processes. That is still under the 3% budget.

The menu bar case is far below the plain fast-tier figure because the scheduler reads only what is displayed: with the default menu bar it skips the network read.

All of these fit the section 5 budget (0.5% menu bar only, 3% with the window open) and leave room for the interface. These figures were measured before the network read was optimized (about 3 ms down to 0.25 ms), so the fast tier now costs less.

## Comparison with `top` and `vm_stat` (phase 1 criterion)

Three runs, each sampled over the same 1 s window as `top -l 2 -s 1`, with `vm_stat` read at the same moment:

| Run | Processor: `top` (user + sys) | Processor: ours | Memory used: `vm_stat`, same formula | Memory used: ours |
|---|---|---|---|---|
| 1 | 18.3% | 17% | 30.1 GB | 30.1 GB |
| 2 | 36.0% | 37% | 30.5 GB | 30.9 GB |
| 3 | 36.1% | 39% | 31.1 GB | 31.2 GB |

Per process (run 3, percent of one core): spotlightknowledged 113% in `top`, 117% here. mediaanalysisd 99% vs 102%. The VM 29.6% vs 27%.

Memory is within 1 percentage point. The processor figures are within 2 points in two runs and 3 points in one. The two tools' 1 s windows are not exactly aligned, and the machine was busy. Still to do: compare against the Activity Monitor window itself, on an idle machine, before phase 1 closes.

## Decisions and follow-ups for the plan

1. **Temperature on M4.** The CPU temperature needs a per-chip key table, built in phase 4 on the test Macs. Today it is the average of up to 8 discovered keys per category, each filtered for plausibility (10–130 °C) on every read. Expect the CPU value to be rough until the table exists.
2. **Processes.** Without a privileged helper, about 30% of processes (system daemons) cannot be read. For v1, show user apps, which are all readable, and leave a privileged helper out of scope. This also keeps the App Store option open for that part.
3. **Storage.** Decide whether to show "available for important usage" (what Finder shows, 5–35 ms every 60 s, about 0.03% of a core) or plain free space (`volumeAvailableCapacity`, under 1 ms).
4. **Distribution.** SMC temperature and fans and libproc for other apps all work unsandboxed. The App Store would remove temperature, fans and probably graphics. This supports the plan's direct-distribution assumption.
