# 05 — Role Memory & Context

## Status
🔴 Not started

## Priority
P1

## Phase
Foundation

## Dependencies
01 — Workflow Graph Data Model, 02 — Node State Machine

## Description

When a user possesses a role, they build context over time: decisions made, code written, conversations had, preferences set. This context must persist across possession sessions so the next occupant (human or AI) has continuity.

## Key Design Decisions

1. **Memory is per-role, not per-user.** When Alice releases "Tech Lead" and Bob takes over, Bob sees the same Tech Lead memory.
2. **Memory is scoped to the workflow.** A "Backend Dev" in Project A has separate memory from "Backend Dev" in Project B.
3. **Structured + freeform.** Key decisions are structured (tags, queries). Raw context is freeform text.
4. **AI and humans share the same memory.** The LLM copilot reads from and writes to the same store.

## Acceptance Criteria

- [ ] `Memory.t` type with structured entries and freeform context
- [ ] Store memory per `(workflow_id, node_id)` pair
- [ ] Add structured entry: tag, content, timestamp
- [ ] Add freeform context: append-only text blob
- [ ] Query memory by tag or keyword
- [ ] Retrieve full context for a role
- [ ] Persist to database (not just in-memory)
- [ ] `.mli` files
- [ ] Tests for store, query, retrieval

## OCaml Types (Draft)

```ocaml
type entry = {
  tag : string;
  content : string;
  timestamp : float;
}

type t = {
  workflow_id : Workflow_id.t;
  node_id : Node_id.t;
  entries : entry list;
  freeform : string;
  updated_at : float;
}

val add_entry : t -> entry -> t
val append_freeform : t -> string -> t
val query_by_tag : t -> tag:string -> entry list
val full_context : t -> string
```

## Database Schema (Draft)

```sql
CREATE TABLE role_memory (
  workflow_id TEXT NOT NULL,
  node_id TEXT NOT NULL,
  entries JSONB NOT NULL DEFAULT '[]',
  freeform TEXT NOT NULL DEFAULT '',
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (workflow_id, node_id)
);
```

## Implementation Notes

- Use PostgreSQL `JSONB` for flexible entry storage
- Consider a size limit on freeform context (e.g., 100KB) to prevent unbounded growth
- Memory is read when a role is possessed and written when released or periodically

## Related Docs

- [`docs/learn-from-best.md`](../docs/learn-from-best.md) — Role memory in Phase 1 roadmap
