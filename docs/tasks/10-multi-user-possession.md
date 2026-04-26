# 10 — Multi-User Role Possession

## Status
🔴 Not started

## Priority
P1

## Phase
Collaboration

## Dependencies
02 — Node State Machine, 09 — WebSocket Layer

## Description

Multiple users can participate in the same workflow, each possessing a different role. Alice is Tech Lead, Bob is Product Manager, Backend Dev and QA are AI. They collaborate by routing tasks to each other.

## Key Design Decisions

1. **One role per user per workflow.** A user cannot possess two roles in the same workflow simultaneously.
2. **Roles can be transferred.** A user can release a role; another user can claim it.
3. **AI roles are auto-claimed when vacant.** Configurable per workflow.
4. **All participants see real-time updates.** Via WebSocket (Task 09).

## Acceptance Criteria

- [ ] Enforce: one user, one role per workflow
- [ ] Release + claim handoff is atomic (no lost tasks)
- [ ] AI auto-claim when a human releases (configurable)
- [ ] Notify all workflow participants when roles change possession
- [ ] Show "who is online" in Project Manager view
- [ ] Handle race conditions: two users trying to claim the same vacant role
- [ ] `.mli` files
- [ ] Tests for handoff, race conditions, auto-claim

## OCaml Types (Draft)

```ocaml
type possession_rule =
  | Manual          (* Only humans can claim, no auto-claim *)
  | Auto_ai         (* AI auto-claims vacant roles *)
  | Queue           (* Tasks queue, no auto-claim, wait for human *)

val claim_role :
  workflow_id:Workflow_id.t ->
  node_id:Node_id.t ->
  user:User_id.t ->
  (Node_state.t, string) result Lwt.t

val release_role :
  workflow_id:Workflow_id.t ->
  node_id:Node_id.t ->
  (Node_state.t, string) result Lwt.t
```

## Implementation Notes

- Use `Lwt_mutex` around the Node State Registry to prevent race conditions
- On release, check the workflow's possession rule to decide if AI should auto-claim
- Broadcast possession changes via WebSocket

## Related Docs

- [`docs/type-driven-scenarios.md`](../docs/type-driven-scenarios.md) — Scenario 1 (Alice & Bob collaboration)
