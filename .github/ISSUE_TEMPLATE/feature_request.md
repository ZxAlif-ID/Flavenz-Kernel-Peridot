---
name: Feature request
about: Suggest a kABI-safe config, patch, or workflow improvement for a future build
title: "[idea] "
labels:
  - enhancement
---

**Problem / motivation**
What is missing or inconvenient today?

**Proposed change**
Be specific — a kABI-safe config option, a patch, a workflow step, or a docs change.

**Constraints**
- **kABI-safe & clean GKI policy**: no experimental schedulers (`BORE`, `ADIOS`), no TCP/scheduler bloat, and no in-kernel root/hiding patches in `ack-clean` (keep `init_boot`-agnostic).
- **Bootloop blocklist**: must NOT enable `CONFIG_CFS_BANDWIDTH`, `CONFIG_CGROUP_PIDS`, `CONFIG_CGROUP_DEVICE`, `CONFIG_BRIDGE_NETFILTER`, or `CONFIG_NF_TABLES`.
- Changes must pass CI gates (`ack-clean` build) and be safe to test via `fastboot boot` RAM-only.

**Alternatives considered**
Anything else you already tried or compared.
