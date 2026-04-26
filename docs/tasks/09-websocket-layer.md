# 09 — WebSocket / Real-time Layer

## Status
🔴 Not started

## Priority
P1

## Phase
Collaboration

## Dependencies
01 — Workflow Graph Data Model, 02 — Node State Machine

## Description

Users need real-time updates when:
- A task arrives at their role
- Another user possesses or releases a role
- An AI agent updates task status
- Tasks move on the Kanban board

This task builds the WebSocket infrastructure using Dream's built-in WebSocket support.

## Key Design Decisions

1. **One WebSocket per user session.** Not per role — a user may switch roles or observe multiple.
2. **Events are typed.** `Task_arrived`, `Role_claimed`, `Role_released`, `Task_status_changed`, etc.
3. **Clients subscribe to workflows.** A user receives events for all workflows they participate in.
4. **Push, not poll.** The server pushes events; clients don't ask.

## Acceptance Criteria

- [ ] WebSocket endpoint: `/ws`
- [ ] Connection authenticated via token
- [ ] Subscribe to workflow events by workflow ID
- [ ] Event types: `task_arrived`, `role_claimed`, `role_released`, `task_updated`, `task_moved`
- [ ] Broadcast events to all subscribers of a workflow
- [ ] Handle disconnections gracefully
- [ ] `.mli` files
- [ ] Tests for connection, subscription, broadcast, disconnect

## OCaml Types (Draft)

```ocaml
type event =
  | Task_arrived of { task_id : Task_id.t; node_id : Node_id.t }
  | Role_claimed of { node_id : Node_id.t; user : User_id.t }
  | Role_released of { node_id : Node_id.t }
  | Task_updated of { task_id : Task_id.t; new_status : Task.status }
  | Task_moved of { task_id : Task_id.t; from_column : string; to_column : string }

val broadcast : workflow_id:Workflow_id.t -> event -> unit Lwt.t
```

## Implementation Notes

- Dream has built-in WebSocket support via `Dream.websocket`
- Maintain a registry of `(workflow_id, websocket) list` protected by `Lwt_mutex`
- Clean up disconnected sockets on error

## Related Docs

- Dream WebSocket docs — https://aantron.github.io/dream/#websockets
