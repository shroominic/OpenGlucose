# ADR 0006 — Share discovery and isolate active sensor sessions

- Status — Proposed
- Date — 2026-12-14
- Owner — `@shroominic`

## Context

The BLE adapter has a process-wide scanner. Two vendor protocols can report
the same address or storage key. A regional variant can require a different
decoder. The previous native factory assumed a single AiDEX driver.

## Decision

Compose a registry at the app boundary. One scan supplies pure classifiers.
Require a unique match. Route by driver ID and check the device and stored
session identity on connection, snapshots and commands. Keep one active
session. New registrations default to manual reconnect, driver-managed
history and no activation. The driver owns authentication, verified profiles
and capability negotiation.

Keep the AiDEX keys and archive schema. Qualify other histories and transfer
markers by driver and wear session. Save optional timing and descriptive
variant fields in restricted state. Restored descriptions have no authority
to select a live profile. Preserve the existing native background protocol
boundary and keep the demo isolated.

## Alternatives

Separate scans would compete for the adapter. Registration order would let
one ambiguous packet pick a protocol. Inferring a market from a phone
setting could select the wrong decoder. Rewriting all stored keys would
introduce an unnecessary migration for existing users.

## Consequences and follow-up controls

A standard BLE integration adds a vendor package and a registration without
changing the dashboard. Additional transports and concurrent connections
need explicit design work. Test cross-driver isolation, physical variants,
history recovery and command gating before enabling an integration. Review
per-source export progress and native background routing independently.
See the [driver guide](../sensor-drivers.md) for the verification matrix.
