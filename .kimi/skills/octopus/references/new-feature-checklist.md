# New Feature Checklist

Read this when adding any new feature to Octopus. Follow these steps in order.

## Overview

A typical feature spans multiple packages. Example: adding a "workflow" resource with CRUD operations.

```
octopus-core     → Domain types, shared logic
octopus-server   → HTTP handlers, MCP tools, DB queries
octopus-web      → Frontend components (if applicable)
dream-mcp        → (only if modifying MCP library itself)
```

## Step-by-Step

### Step 1: Domain Types (octopus-core)

**File:** `packages/octopus-core/src/types.ml` or new module

```ocaml
module Workflow = struct
  type t = {
    id : Id.Workflow.t;
    name : string;
    status : [ `Active | `Draft | `Archived ];
    created_at : float;
  }

  let equal w1 w2 = Id.Workflow.equal w1.id w2.id
end
```

Add the ID module if it doesn't exist:
```ocaml
(* In id.ml or types.ml *)
module Workflow = Id.Make ()
```

**Also add:** `[@@deriving yojson]` to serializable types. The opaque ID modules already expose `to_yojson` / `of_yojson` — derived serializers will use them automatically.

```ocaml
type t = {
  id : Id.Workflow.t;
  name : string;
  status : [ `Active | `Draft | `Archived ];
  created_at : float;
} [@@deriving yojson]
```

### Step 2: Database Queries (octopus-server)

**File:** `packages/octopus-server/src/db_queries.ml` (create if doesn't exist)

Centralize all SQL. Don't inline queries in handlers.

```ocaml
let list_workflows =
  Caqti_type.(unit ->* t4 string string string float)
    {| SELECT id, name, status, created_at FROM workflows |}

let get_workflow_by_id =
  Caqti_type.(string ->! t4 string string string float)
    {| SELECT id, name, status, created_at FROM workflows WHERE id = ? |}
```

**Conversion function:**
```ocaml
let workflow_of_row (id, name, status, created_at) : Workflow.t =
  { id = Id.Workflow.wrap id
  ; name
  ; status =
      (match status with
       | "active" -> `Active
       | "draft" -> `Draft
       | _ -> `Archived)
  ; created_at
  }
```

### Step 3: HTTP Handler (octopus-server)

**File:** `packages/octopus-server/src/main.ml` or dedicated handler module

```ocaml
let handle_list_workflows db _req =
  let* result = Caqti_lwt_unix.Pool.use (fun conn ->
    let* workflows = Db_queries.list_workflows () conn in
    Lwt.return_ok (List.map Db_queries.workflow_of_row workflows)
  ) db in
  match result with
  | Ok workflows ->
      Dream.json (Yojson.Safe.to_string (workflow_list_to_yojson workflows))
  | Error e ->
      Dream.respond ~status:`Internal_Server_Error (Caqti_error.show e)
```

Add to router:
```ocaml
Dream.get "/api/workflows" (handle_list_workflows db);
```

### Step 4: MCP Tool (octopus-server)

**File:** `packages/octopus-server/src/main.ml` in `setup_mcp ()`

If the feature benefits from LLM introspection, add an MCP tool:

```ocaml
Dream_mcp.add_tool mcp
  {
    name = "list_workflows";
    description = "List all workflows in the system";
    input_schema = `Assoc [];
    handler = fun _params ->
      let* result = Caqti_lwt_unix.Pool.use ... db in
      match result with
      | Ok workflows ->
          Lwt.return_ok (`List (List.map Workflow.to_json workflows))
      | Error e ->
          Lwt.return_error (Caqti_error.show e)
  };
```

See [dream-mcp-guide.md](dream-mcp-guide.md) for detailed handler patterns.

### Step 5: Telemetry

Add telemetry events at key points:

```ocaml
(* When operation starts *)
Octopus_core.Telemetry.info ~source:"workflow_api"
  ~data:[("action", "list"); ("user", user_id)]
  "Listing workflows"

(* When operation completes *)
Octopus_core.Telemetry.info ~source:"workflow_api"
  ~data:[("count", string_of_int count); ("duration_ms", string_of_int ms)]
  "Workflows listed"
```

### Step 6: Tests

**Pure functions:** Test directly with Alcotest
```ocaml
let test_workflow_json_roundtrip () =
  let wf = { id = Id.Workflow.wrap "1"; name = "Test"; status = `Active; created_at = 0.0 } in
  let json = workflow_to_yojson wf in
  let wf' = workflow_of_yojson json |> Result.get_ok in
  Alcotest.(check bool) "roundtrip" true (Workflow.equal wf wf')
```

**Lwt functions:** Use `Lwt_main.run` in tests
```ocaml
let test_list_workflows () =
  Lwt_main.run
    (let* db = Test_helpers.setup_db () in
     let* result = Db_queries.list_workflows () db in
     Alcotest.(check int) "returns workflows" 2 (List.length result);
     Lwt.return_unit)
```

**Test file:** `packages/octopus-core/test/test_workflow.ml` or `packages/octopus-server/test/test_workflow_api.ml`

### Step 7: Interface File

**File:** `.mli` for every new public module.

```ocaml
(* workflow.mli *)
type t

type status = [ `Active | `Draft | `Archived ]

val equal : t -> t -> bool
(* [@@deriving yojson] generates these automatically *)
(* val workflow_to_yojson : t -> Yojson.Safe.t *)
(* val workflow_of_yojson : Yojson.Safe.t -> (t, string) Result.t *)
```

### Step 8: Quality Checks

Run before committing:

```bash
dune build          # Zero warnings
dune test           # All tests pass
dune build @fmt --auto-promote   # Code formatted
```

Or use:
```bash
make check
```

## Verification Checklist

- [ ] Domain types defined with opaque IDs
- [ ] DB queries centralized (not inline)
- [ ] HTTP handler returns proper JSON
- [ ] MCP tool added (if introspection needed)
- [ ] Telemetry events emitted
- [ ] Tests written (pure + Lwt)
- [ ] `.mli` file for public module
- [ ] `dune build` with zero warnings
- [ ] `dune test` passes
- [ ] `dune build @fmt` shows no violations
