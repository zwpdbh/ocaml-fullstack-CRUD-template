# 03 — Task Protocol

## Status
🔴 Not started

## Priority
P0

## Phase
Foundation

## Dependencies
01 — Workflow Graph Data Model

## Description

Tasks are the structured messages that flow between roles in a workflow. Unlike the Elixir prototype where arbitrary chat messages flowed between nodes, Octopus enforces that **only structured tasks cross role boundaries**.

A task has: title, description, acceptance criteria, deadline, priority, assignee, and a lifecycle state. Tasks flow along workflow edges.

## Key Design Decisions

1. **Tasks are immutable once created.** Updates create new versions or new tasks.
2. **Tasks have a single assignee** — the role they are routed to.
3. **Task history is fully logged** — every state change, rejection, escalation is recorded.
4. **Tasks can be created by humans, AI, or the runtime** (e.g., auto-escalation). The recipient cannot distinguish the source.

## Acceptance Criteria

- [ ] `Task.t` type with all fields
- [ ] `Task.Priority` type: Low | Medium | High | Critical
- [ ] `Task.Status` type: Created | Assigned | Accepted | Rejected | Working | Blocked | In_review | Completed | Escalated
- [ ] Validation on create: non-empty title, valid deadline format, non-empty assignee
- [ ] JSON serialization (Yojson) for API transport
- [ ] Database schema with migrations for `tasks` and `task_history` tables
- [ ] CRUD: create, update status, add comment, assign, reassign
- [ ] History tracking: every status change logged with timestamp, actor, reason
- [ ] `.mli` files
- [ ] Tests for validation, status transitions, JSON round-trip

## OCaml Types (Draft)

```ocaml
type priority = Low | Medium | High | Critical

type status =
  | Created
  | Assigned
  | Accepted
  | Rejected
  | Working
  | Blocked
  | In_review
  | Completed
  | Escalated

type t = {
  id : Task_id.t;
  title : string;
  description : string;
  acceptance_criteria : string list;
  deadline : string option;
  priority : priority;
  assignee : Node_id.t;
  status : status;
  created_by : Actor.t;
  created_at : float;
  updated_at : float;
}

type history_entry = {
  task_id : Task_id.t;
  timestamp : float;
  actor : Actor.t;
  from_status : status;
  to_status : status;
  reason : string option;
}
```

## Database Schema (Draft)

```sql
CREATE TABLE tasks (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  acceptance_criteria TEXT[] DEFAULT '{}',
  deadline TEXT,
  priority TEXT NOT NULL DEFAULT 'medium',
  assignee TEXT NOT NULL REFERENCES nodes(id),
  status TEXT NOT NULL DEFAULT 'created',
  created_by TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE task_history (
  id TEXT PRIMARY KEY,
  task_id TEXT NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
  timestamp TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  actor TEXT NOT NULL,
  from_status TEXT NOT NULL,
  to_status TEXT NOT NULL,
  reason TEXT
);
```

## Implementation Notes

- Use `Actor.t` to represent who created/acted on a task (could be a user, an AI agent, or the system)
- Centralize task transition logic — don't let handlers mutate status directly
- Consider using a state machine function: `val transition : t -> action:Action.t -> (t, string) result`

## Related Docs

- [`docs/learn-from-best.md`](../docs/learn-from-best.md) — Three-layer interaction model
- [`packages/learn-ocaml/src/task_protocol.mli`](../packages/learn-ocaml/src/task_protocol.mli) — Practice exercise
