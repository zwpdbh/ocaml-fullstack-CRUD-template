# 01 — Workflow Graph Data Model

## Status
🟡 In progress — domain types defined, pure functions implemented and tested

## Priority
P0

## Phase
Foundation

## Dependencies
None

## Description

A workflow is a project's org chart. It is a directed graph where:
- **Nodes** are roles (e.g., "Product Manager", "Tech Lead", "Backend Dev")
- **Edges** define who tasks can be routed to (e.g., PM → TL → Dev → QA)

This task creates the core data types and persistence layer for workflows.

## Key Design Decisions

1. **Workflow is the aggregate root.** It encapsulates nodes and edges; all mutations go through it.
2. **Nodes have roles, skills, and position.** A node is a role that can be occupied by a human or AI.
3. **Edges are directed.** Tasks flow from one role to another.
4. **Cycles are allowed in the graph.** Review loops (Dev → Reviewer → Dev) are valid workflows.
5. **Connectivity is required for activation.** Every node must be reachable (undirected) before a workflow can go Active.
6. **Only Draft workflows can be mutated.** Active workflows are immutable.
7. **No self-loops or duplicate directed edges.** Enforced at the domain level.

## Acceptance Criteria

- [x] `Workflow.t` type with: `id`, `name`, `description`, `status`, `nodes`, `edges`
- [x] `Node.t` type with: `id`, `workflow_id`, `role_name`, `skills : string list`, `position` (value object)
- [x] `Edge.t` type with: `id`, `workflow_id`, `from_node`, `to_node`, `label`
- [x] Pure domain operations: `create`, `add_node`, `add_edge`, `remove_node`, `remove_edge`, `activate`, `deactivate`
- [x] Validation: self-loops, missing endpoints, duplicate edges, connectivity, draft-only mutations
- [x] Query functions: `find_node`, `find_edge`, `node_edges`, `has_node`, `has_edge`
- [x] `.mli` domain contract
- [x] Tests for all operations and validation rules
- [x] Database schema with Caqti migrations for `workflows`, `nodes`, `edges` tables
- [x] Persistence layer (DB queries + repository module)
- [x] JSON serialization for API responses

## OCaml Types (Final)

Defined in `packages/octopus-core/src/workflow_graph.mli`:

```ocaml
module Workflow_id = Id.Workflow
module Node_id = Id.Node
module Edge_id = Id.Edge

type workflow_status = Draft | Active

type position = { x : float; y : float }

type node = {
  id : Node_id.t;
  workflow_id : Workflow_id.t;
  role_name : string;
  skills : string list;
  position : position;
}

type edge = {
  id : Edge_id.t;
  workflow_id : Workflow_id.t;
  from_node : Node_id.t;
  to_node : Node_id.t;
  label : string option;
}

type workflow = {
  id : Workflow_id.t;
  name : string;
  description : string option;
  status : workflow_status;
  nodes : node list;
  edges : edge list;
}

val create : id:Workflow_id.t -> name:string -> ?description:string -> unit -> workflow
val add_node  : workflow -> id:Node_id.t -> role_name:string -> ?skills:string list -> ?position:position -> unit -> (node * workflow, string) Result.t
val add_edge  : workflow -> id:Edge_id.t -> from_node:Node_id.t -> to_node:Node_id.t -> ?label:string -> unit -> (edge * workflow, string) Result.t
val remove_node : workflow -> Node_id.t -> (workflow, string) Result.t
val remove_edge : workflow -> Edge_id.t -> (workflow, string) Result.t
val activate : workflow -> (workflow, string) Result.t
val deactivate : workflow -> (workflow, string) Result.t
val validate : workflow -> (unit, string list) Result.t
```

## Files Added / Modified

- `packages/octopus-core/src/id.ml{,i}` — added `Edge` opaque ID module
- `packages/octopus-core/src/workflow_graph.mli` — domain contract
- `packages/octopus-core/src/workflow_graph.ml` — pure domain implementation
- `packages/octopus-core/test/test_workflow_graph.ml` — 9 test cases
- `packages/octopus-core/test/dune` — registered new test executable

## Database Schema

### Target Schema

```sql
CREATE TABLE workflows (
  id VARCHAR(255) PRIMARY KEY,
  name VARCHAR(255) NOT NULL,
  description TEXT,
  status VARCHAR(50) NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'active')),
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
);

CREATE TABLE nodes (
  id VARCHAR(255) PRIMARY KEY,
  workflow_id VARCHAR(255) NOT NULL REFERENCES workflows(id) ON DELETE CASCADE,
  role_name VARCHAR(255) NOT NULL,
  skills TEXT[] NOT NULL DEFAULT '{}',
  position_x REAL NOT NULL DEFAULT 0,
  position_y REAL NOT NULL DEFAULT 0,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_nodes_workflow_id ON nodes(workflow_id);

CREATE TABLE edges (
  id VARCHAR(255) PRIMARY KEY,
  workflow_id VARCHAR(255) NOT NULL REFERENCES workflows(id) ON DELETE CASCADE,
  from_node_id VARCHAR(255) NOT NULL REFERENCES nodes(id) ON DELETE CASCADE,
  to_node_id VARCHAR(255) NOT NULL REFERENCES nodes(id) ON DELETE CASCADE,
  label TEXT,
  created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
  UNIQUE (workflow_id, from_node_id, to_node_id)
);

CREATE INDEX idx_edges_workflow_id ON edges(workflow_id);
CREATE INDEX idx_edges_from_node ON edges(from_node_id);
CREATE INDEX idx_edges_to_node ON edges(to_node_id);
```

### Migration Status

| File | Status | Notes |
|---|---|---|
| `20260425104533_add_workflows_table.up.sql` | ✅ Fixed | Added `updated_at` and `CHECK (status IN ('draft', 'active'))`. |
| `20260425105629_add_nodes_table.up.sql` | ✅ Fixed | Replaced `name`/`status` with `role_name`, `skills TEXT[]`, `position_x`, `position_y`. Added FK constraint. |
| `20260426083149_add_edges_table.{up,down}.sql` | ✅ Created | New table with FKs to `workflows` and `nodes`, unique constraint on `(workflow_id, from_node_id, to_node_id)`. |

**Applied cleanly** via `make db.down && drop tables && dune exec octopus-migrate -- up --database=...`

### Caqti Type Mappings

```ocaml
(* workflows: id, name, description, status *)
let workflow_by_id =
  Caqti_type.(string ->! t4 string string (option string) string)
    {| SELECT id, name, description, status FROM workflows WHERE id = ? |}

(* nodes: id, workflow_id, role_name, skills, position_x, position_y *)
let nodes_by_workflow_id =
  Caqti_type.(string ->* t6 string string string (array string) float float)
    {| SELECT id, workflow_id, role_name, skills, position_x, position_y
       FROM nodes WHERE workflow_id = ? |}

(* edges: id, workflow_id, from_node_id, to_node_id, label *)
let edges_by_workflow_id =
  Caqti_type.(string ->* t5 string string string string (option string))
    {| SELECT id, workflow_id, from_node_id, to_node_id, label
       FROM edges WHERE workflow_id = ? |}
```

### Repository Design

The `workflow` type is an aggregate root in the domain but normalized across three tables in the DB. The repository module must reconstruct it:

```ocaml
(* packages/octopus-server/src/workflow_repo.mli *)

type db_uri = string

val find_by_id : db_uri -> Workflow_graph.Workflow_id.t -> (Workflow_graph.workflow, string) Result.t Lwt.t
(** Fetch workflow + all nodes + all edges by workflow ID. *)

val insert : db_uri -> Workflow_graph.workflow -> (unit, string) Result.t Lwt.t
(** Persist a complete workflow aggregate (nodes and edges included). *)

val update_nodes_and_edges : db_uri -> Workflow_graph.workflow -> (unit, string) Result.t Lwt.t
(** Replace all nodes and edges for an existing workflow. Use inside a transaction. *)
```

**Key patterns:**
- Wrap multi-table writes in a `BEGIN ... COMMIT` transaction so the aggregate stays consistent.
- On `find_by_id`, query `workflows` first, then `nodes` and `edges` in parallel (or via JOIN), then assemble into `Workflow_graph.workflow`.
- Use `Id.Workflow.unwrap`, `Id.Node.unwrap`, `Id.Edge.unwrap` when binding IDs to Caqti parameters.
- Use `Id.Workflow.wrap`, `Id.Node.wrap`, `Id.Edge.wrap` when reading string IDs from rows.

## Implementation Notes

- Use Caqti for database access
- Centralize SQL queries in a dedicated module (per AGENTS.md)
- Use opaque ID types via `Id.Make()` for `Workflow_id`, `Node_id`, `Edge_id`
- Consider using `Yojson` for JSON serialization of the graph (for API responses)

## Related Docs

- [`docs/learn-from-best.md`](../docs/learn-from-best.md) — Design vision
- [`docs/type-driven-scenarios.md`](../docs/type-driven-scenarios.md) — Role state scenarios
- AGENTS.md — Database conventions
