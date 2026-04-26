# 08 — Workflow Designer API

## Status
🔴 Not started

## Priority
P1

## Phase
Foundation

## Dependencies
01 — Workflow Graph Data Model

## Description

The backend API that powers the visual workflow designer (React Flow canvas). Users in Hat 2 use this to create workflows, add/remove roles, draw edges, and configure skills.

## Key Design Decisions

1. **CRUD for workflows, nodes, edges.** Standard REST-ish endpoints.
2. **Validation on every mutation.** Cycles rejected, orphaned nodes handled, duplicate edges prevented.
3. **Positions are stored.** So the canvas layout persists across sessions.
4. **Skills are attached to nodes.** Not to users or agents — the role has the skill.

## Acceptance Criteria

- [ ] `POST /api/workflows` — create workflow
- [ ] `GET /api/workflows/:id` — fetch workflow with nodes and edges
- [ ] `PUT /api/workflows/:id` — update name/description
- [ ] `DELETE /api/workflows/:id` — delete workflow and all related data
- [ ] `POST /api/workflows/:id/nodes` — add node
- [ ] `PUT /api/workflows/:id/nodes/:node_id` — update node (role, skills, position)
- [ ] `DELETE /api/workflows/:id/nodes/:node_id` — remove node (and attached edges)
- [ ] `POST /api/workflows/:id/edges` — add edge
- [ ] `DELETE /api/workflows/:id/edges/:edge_id` — remove edge
- [ ] Validation: no cycles, edge endpoints exist, no duplicate edges
- [ ] `.mli` files
- [ ] Tests for all endpoints and validation rules

## OCaml Types (Draft)

```ocaml
type create_workflow_req = {
  name : string;
  description : string;
}

type create_node_req = {
  role_name : string;
  skills : string list;
  position_x : float;
  position_y : float;
}

type create_edge_req = {
  from_node_id : Node_id.t;
  to_node_id : Node_id.t;
}
```

## Implementation Notes

- Use Dream handlers for HTTP endpoints
- Use `Yojson` for request/response JSON
- Return appropriate HTTP status codes (201 Created, 400 Bad Request, 404 Not Found, 409 Conflict for cycles)

## Related Docs

- [`docs/learn-from-best.md`](../docs/learn-from-best.md) — Visual workflow designer in the prototype
