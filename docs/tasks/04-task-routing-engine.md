# 04 — Task Routing Engine

## Status
🔴 Not started

## Priority
P0

## Phase
Foundation

## Dependencies
01 — Workflow Graph Data Model, 03 — Task Protocol

## Description

When a role creates or completes a task, the routing engine decides where it goes next. Tasks flow **only along workflow edges**.

This is the postal service of Octopus: it receives a task, looks at the workflow graph, and delivers it to the correct downstream role.

## Key Design Decisions

1. **Tasks flow downward by default.** A task created by a manager flows to their direct reports.
2. **Escalation flows upward.** A blocked or rejected task can bubble up to the parent role.
3. **No broadcast.** The Elixir prototype had `@broadcast` — this is removed. Tasks are point-to-point along edges.
4. **Vacant roles queue tasks.** If a role has no occupant, the task waits in a queue until someone claims it.

## Acceptance Criteria

- [ ] `Route.t` type representing a routing decision
- [ ] Route a task from one node to another along an edge
- [ ] Validate that the route follows an existing edge in the workflow graph
- [ ] Queue tasks for vacant roles (do not drop them)
- [ ] Escalation: when a task is rejected N times, auto-route to the upstream node
- [ ] Handle reassignments: a human in Hat 2 can reroute any task to any node
- [ ] Notify the occupant when a task arrives (push via WebSocket later, stub now)
- [ ] `.mli` files
- [ ] Tests for routing, escalation, queuing, invalid routes

## OCaml Types (Draft)

```ocaml
type route = {
  task : Task.t;
  from_node : Node_id.t;
  to_node : Node_id.t;
  route_type : route_type;
}

and route_type =
  | Downstream      (* Normal flow along edge *)
  | Escalation      (* Blocked/rejected, bubbling up *)
  | Reassignment    (* Admin override from Hat 2 *)

val route_task :
  workflow:Workflow.t ->
  from:Node_id.t ->
  task:Task.t ->
  (route, string) result Lwt.t

val escalate :
  workflow:Workflow.t ->
  task:Task.t ->
  (route, string) result Lwt.t
```

## Implementation Notes

- Needs access to both the Workflow Graph (for topology) and Node State Registry (for occupancy)
- For escalation, walk upward in the graph until finding a node with a human occupant or reaching the root
- The queue for vacant roles can be an in-memory `Map` from `Node_id.t` to `Task.t list`, persisted to DB on shutdown

## Related Docs

- [`docs/type-driven-scenarios.md`](../docs/type-driven-scenarios.md) — Scenario 1 (Alice & Bob) shows routing in action
- [`packages/learn-ocaml/src/workflow_graph.mli`](../packages/learn-ocaml/src/workflow_graph.mli) — Graph exercise
