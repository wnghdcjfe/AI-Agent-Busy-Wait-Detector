# AI Agent Busy-Wait Detector

Detects Claude Code, Codex, and OMX shell wrappers that keep burning CPU after the real agent task has ended. It also highlights high-CPU and high-memory processes even when they are not busy-wait loops.

The project ships two surfaces over the same core detector:

- `AgentHeatMonitor`: a macOS menu-bar app.
- `agent-heat`: a CLI for scanning, JSON output, and safe termination.

## Why

AI coding agents can leave orphan shell processes behind. A common failure mode is a shell wrapper running a busy-wait loop such as:

```sh
while kill -0 %1 2>/dev/null; do :; done
```

When the real child process is gone, that wrapper can still consume close to one CPU core for hours or days.

## Build

```sh
swift build
```

## Test

```sh
swift test
```

## CLI

Scan the current machine:

```sh
swift run agent-heat scan
```

Emit JSON:

```sh
swift run agent-heat scan --json
```

Safely terminate a high-confidence candidate:

```sh
swift run agent-heat kill --pid 12345 --safe
```

Dry-run the safety gate:

```sh
swift run agent-heat kill --pid 12345 --safe --dry-run
```

## Menu-Bar App

```sh
swift run AgentHeatMonitor
```

The app shows:

- AI-agent busy-wait suspects
- Claude/Codex process CPU and memory usage
- high CPU or memory resource pressure findings
- safety reasons
- top CPU and top memory processes
- load, swap, memory pressure, and battery temperature when macOS exposes them
- a `TERM` button only for candidates that pass the safety gate

## Safety Model

A process is marked safe to terminate only when the detector sees a strong combination of:

- shell wrapper process
- no child processes
- parent is launchd or the process is long-running
- high CPU usage
- Claude/Codex/OMX evidence in the command line
- busy-wait evidence in the command line

The kill command rescans the machine immediately before sending `TERM`, so stale scan output is not trusted.

## Resource Pressure Findings

Resource pressure findings are separate from busy-wait suspects. A process can be reported when it crosses conservative CPU or memory thresholds even if there is no busy-wait loop in the command line:

- CPU warning starts at 50% and high CPU starts at 80%.
- Memory RSS warning starts at 1 GB and high memory starts at 2 GB.
- Memory percentage warning starts at 10% and high memory share starts at 20%.
- Claude, Codex, or OMX command evidence is included when present, but generic high-resource processes can also be reported.

These findings are review-only. They do not pass the safe termination gate unless they also satisfy the busy-wait safety model.

## Limitations

- The detector estimates thermal impact from process and system indicators. It does not calculate exact watts or use private SMC APIs.
- Resource pressure findings are point-in-time readings. Sustained pressure needs repeated scans or a future history feature.
- AppKit menu-bar behavior is intended for macOS GUI sessions.
- Command output formats can vary by macOS release; parsers are defensive and covered with fixtures.
