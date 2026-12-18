# ADR-002: Drop the Raspberry Pi demonstration

- Status: accepted
- Date: 2026-12-18
- Supersedes: decision 5 of [ADR-001](001-cloud-models-and-two-machine-setup.md)

## Context

ADR-001 planned a one-off video of a small local model on a Raspberry Pi attempting the
kit's smoke task. It was channel content only and never part of development. With 18 days
to the 2027-01-05 deadline, the time it needs (Pi setup, a local model server, a
local-only entry, filming) is better spent on the harness.

## Decision

No Raspberry Pi demonstration before the deadline. Every other ADR-001 decision stands:
the cloud model ladder, Argon as submission model and referee, Argon as the local judge,
and the Mac plus GCP VM setup.

## Consequences

- One less setup to build and maintain; the Mac's only model traffic goes to Vertex AI.
- The channel's angle is "weak model versus strong model" alone.
- A model running on a Pi remains a candidate for the RC phase, after the deadline,
  under its own ADR.
