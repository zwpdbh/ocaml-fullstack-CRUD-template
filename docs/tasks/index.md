# Octopus Implementation Task Index

This directory tracks the implementation of Octopus features, migrated from the Elixir prototype (`octopus_umbrella`) with modifications from the new design in `docs/learn-from-best.md`.

The design shifts from "chat flows between nodes" to **"structured tasks flow between roles"**. A workflow is an org chart. Humans and AI possess roles one at a time. Users interact via Kimi CLI when in a role. A separate dashboard provides oversight.

---

## Status Legend

| Status | Meaning |
|---|---|
| 🔴 Not started | No code written yet |
| 🟡 In progress | Some code exists, tests may fail |
| 🟢 Done | Builds, tests pass, reviewed |

## Priority Legend

| Priority | Meaning |
|---|---|
| P0 | Blocker — later tasks depend on this |
| P1 | Needed for MVP |
| P2 | Important but can be deferred |

---

## Task List

| # | Task | Phase | Status | Priority | Depends on |
|---|------|-------|--------|----------|------------|
| 01 | [Workflow Graph Data Model](01-workflow-graph-model.md) | Foundation | 🟡 In progress | P0 | — |
| 02 | [Node State Machine](02-node-state-machine.md) | Foundation | 🔴 Not started | P0 | 01 |
| 03 | [Task Protocol](03-task-protocol.md) | Foundation | 🔴 Not started | P0 | 01 |
| 04 | [Task Routing Engine](04-task-routing-engine.md) | Foundation | 🔴 Not started | P0 | 01, 03 |
| 05 | [Role Memory & Context](05-role-memory.md) | Foundation | 🔴 Not started | P1 | 01, 02 |
| 06 | [Kimi CLI Interface](06-kimi-cli.md) | Foundation | 🔴 Not started | P1 | 02, 03 |
| 07 | [Task Board (Kanban)](07-task-board.md) | Foundation | 🔴 Not started | P1 | 03, 04 |
| 08 | [Workflow Designer API](08-workflow-designer-api.md) | Foundation | 🔴 Not started | P1 | 01 |
| 09 | [WebSocket / Real-time Layer](09-websocket-layer.md) | Collaboration | 🔴 Not started | P1 | 01, 02 |
| 10 | [Multi-User Role Possession](10-multi-user-possession.md) | Collaboration | 🔴 Not started | P1 | 02, 09 |
| 11 | [Human-in-the-Loop Approval](11-human-approval.md) | Autonomy | 🔴 Not started | P2 | 02, 03 |
| 12 | [AI Role Occupation](12-ai-occupation.md) | Autonomy | 🔴 Not started | P2 | 02, 05 |

---

## Phase Overview

### Phase 1: Foundation — "Can a human possess a role?"
Tasks 01–08. Build the core abstractions: workflow graph, role state machine, task protocol, routing, memory, CLI, task board, and management API.

### Phase 2: Collaboration — "Can multiple humans work together?"
Tasks 09–10. WebSocket layer for real-time updates, multiple users possessing different roles on the same workflow.

### Phase 3: Autonomy — "Can AI occupy roles?"
Tasks 11–12. AI takes vacant roles, executes autonomously, asks for human approval when stuck.

### Phase 4: Scale — "Can this run a real company?"
Not yet tracked. Sprint planning, Jira sync, notifications, audit log.

### Phase 5: Enterprise
Not yet tracked. 2FA, role templates, clustering, analytics.

---

## How to Use This

1. Pick the lowest-numbered 🔴 task that has all its dependencies 🟢.
2. Read its `.md` file for design context and acceptance criteria.
3. Create a branch (if using git) and implement.
4. Update the task file's **Status** to 🟡 while working, 🟢 when done.
5. Update this `index.md` to reflect the new status.
