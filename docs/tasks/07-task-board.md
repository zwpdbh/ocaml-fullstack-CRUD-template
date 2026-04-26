# 07 — Task Board (Kanban)

## Status
🔴 Not started

## Priority
P1

## Phase
Foundation

## Dependencies
03 — Task Protocol, 04 — Task Routing Engine

## Description

A Jira-like Kanban board per workflow. Columns are derived from task status: Pending → In Progress → Done → Blocked. Users in Hat 2 (Project Manager view) see the full board. Users in Hat 1 (Role Player) see only tasks relevant to their role.

## Key Design Decisions

1. **One board per workflow.** All tasks in a project are on the same board.
2. **Columns are derived from status, not custom.** Keeps it simple: Pending, In Progress, Done, Blocked.
3. **Tasks can be dragged between columns.** This changes their status and may trigger routing.
4. **Filtering by role, assignee, priority.** The board is useful only if you can focus.

## Acceptance Criteria

- [ ] Board type: collection of tasks grouped by status column
- [ ] Query tasks for a workflow with optional filters (assignee, priority, status)
- [ ] Move task between columns → updates status, logs history
- [ ] Show task count per column
- [ ] Show overdue tasks highlighted
- [ ] API endpoint: `GET /api/workflows/:id/tasks?status=&assignee=&priority=`
- [ ] `.mli` files
- [ ] Tests for queries, moves, filtering

## OCaml Types (Draft)

```ocaml
type column = {
  status : Task.status;
  tasks : Task.t list;
  count : int;
}

type board = {
  workflow_id : Workflow_id.t;
  columns : column list;
}

val fetch_board :
  workflow_id:Workflow_id.t ->
  ?filter_assignee:Node_id.t ->
  ?filter_priority:Task.priority ->
  unit ->
  board Lwt.t

val move_task :
  task_id:Task_id.t ->
  to_status:Task.status ->
  (Task.t, string) result Lwt.t
```

## Implementation Notes

- Backend only for this task. Frontend board rendering is a separate task.
- Use the existing `Task` module and database schema
- Moving a task to "In Progress" might trigger task routing if it was just assigned

## Related Docs

- [`docs/learn-from-best.md`](../docs/learn-from-best.md) — Feature comparison (Multica has Kanban)
