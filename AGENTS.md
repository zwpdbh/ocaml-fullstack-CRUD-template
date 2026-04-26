# AGENTS.md

Instructions for AI agents working on OCaml codebases.

Use this as a reference for idiomatic, production-quality OCaml — especially for complex systems with HTTP APIs, databases, and concurrency.

---

## Philosophy

OCaml's greatest strength is its **type system**. Write code that uses types to prevent bugs, not just describe shapes. Prefer compile-time guarantees over runtime checks.

> **Golden rule:** If a bad state is possible, make it unrepresentable.

---

## Build & Run

Standard commands for a Dune-based OCaml project:

```bash
# Check environment
make doctor        # if your project has this

# Setup
make init          # or: opam install . --deps-only && dune build

# Daily workflow
dune build         # Compile everything
dune test          # Run all tests
dune build @fmt --auto-promote   # Format code
dune build @doc    # Generate documentation

# Watch mode
dune build -w      # Rebuild on file changes
dune build -w @runtest  # Re-run tests on file changes
```

**Always run `dune build` after making changes.** The OCaml LSP can lag behind the actual build.

---

## Functional Programming Principles

### Immutability by default

**CORRECT:** Transform data, return new values.

```ocaml
let add_user users user = user :: users

let mark_active users user_id =
  List.map
    (fun u ->
      if Id.User.equal u.id user_id then { u with status = `Active } else u)
    users
```

**WRONG:** Mutate refs without justification.

```ocaml
(* AVOID — only use mutable state for caches, connection pools, registries *)
let users = ref []
let add_user user = users := user :: !users
```

### Make illegal states unrepresentable

Use the type system to prevent nonsense at compile time.

**CORRECT:**

```ocaml
type user_status = [ `Active | `Inactive | `Banned ]

type user = {
  id : Id.User.t;
  email : string;
  status : user_status;
}
```

**WRONG:**

```ocaml
(* Stringly-typed — errors only caught at runtime *)
type user = {
  id : string;
  status : string;  (* "active", "inactive", ... *)
}
```

### Prefer records over tuples for >2 fields

**CORRECT:**

```ocaml
type connection_info = {
  host : string;
  port : int;
  database : string;
}
```

**WRONG:**

```ocaml
(* What does the 3rd string mean? *)
let connect (host, port, db) = ...
```

---

## Error Handling

### Use `Result.t` and `Option.t`, not exceptions

**CORRECT:**

```ocaml
let parse_user_id s =
  if String.length s > 0 then Ok (Id.User.wrap s)
  else Error "user_id cannot be empty"

let find_user users user_id =
  List.find_opt (fun u -> Id.User.equal u.id user_id) users
```

**WRONG:**

```ocaml
(* AVOID — exceptions bypass the type system *)
let parse_user_id s =
  if String.length s = 0 then failwith "empty id"
  else Id.User.wrap s

let find_user users user_id =
  List.find (fun u -> Id.User.equal u.id user_id) users  (* raises Not_found *)
```

### Propagate errors explicitly in Lwt

**CORRECT:**

```ocaml
open Lwt.Syntax

let fetch_user db id :
    (user, string) Result.t Lwt.t =
  let* result = Db.query_user db id in
  match result with
  | Ok rows -> Lwt.return_ok rows
  | Error e -> Lwt.return_error (Caqti_error.show e)
```

**WRONG:**

```ocaml
(* AVOID — Lwt.catch should be used sparingly, not as default control flow *)
let fetch_user db id =
  Lwt.catch
    (fun () -> Db.query_user db id)
    (fun exn -> Lwt.return_error "db failed")
```

### Use `let*` for monadic binds

**CORRECT:**

```ocaml
let create_user db req =
  let open Lwt.Syntax in
  let* body = Dream.body req in
  let* parsed = parse_user_json body |> Lwt.return in
  match parsed with
  | Error msg -> Dream.respond ~status:`Bad_Request msg
  | Ok user ->
      let* () = Db.insert_user db user in
      Dream.json (user_to_json user)
```

**WRONG:**

```ocaml
(* AVOID — callback pyramids are hard to read and maintain *)
let create_user db req =
  Dream.body req >>= fun body ->
  parse_user_json body |> Lwt.return >>= fun parsed ->
  match parsed with
  | ...
```

---

## Type-Driven Design

### Opaque IDs everywhere

Always use opaque types for entity identifiers. Never pass raw strings around.

**CORRECT:**

```ocaml
(* id.ml *)
module type S = sig
  type t
  val wrap : string -> t
  val unwrap : t -> string
  val compare : t -> t -> int
  val equal : t -> t -> bool
end

module Make () : S = struct
  type t = string
  let wrap x = x
  let unwrap x = x
  let compare = String.compare
  let equal = String.equal
end

module User = Make ()
module Order = Make ()

(* usage *)
let route_order ~(user_id : Id.User.t) ~(order_id : Id.Order.t) =
  ...
```

**WRONG:**

```ocaml
(* AVOID — string IDs are interchangeable by accident *)
let route_order ~user_id ~order_id =
  (* both are strings — easy to swap at call sites *)
  ...
```

### Phantom types for extra safety

When a type alias isn't enough, use phantom types.

```ocaml
type 'a id = string

module User_id : sig
  type t = private [ `user ] id
  val of_string : string -> t
end = struct
  type t = [ `user ] id
  let of_string x = x
end
```

### JSON Serialization

Always derive JSON serializers with `ppx_deriving_yojson`. Never write manual `Yojson.Safe.t` constructors for domain types.

**CORRECT:**

```ocaml
type workflow_status = Draft | Active [@@deriving yojson]

type node = {
  id : Node_id.t;
  role_name : string;
  skills : string list;
  position : position;
} [@@deriving yojson]
```

**WRONG:**

```ocaml
(* AVOID — manual constructors are verbose, error-prone, and drift from types *)
let node_to_json n =
  `Assoc [
    ("id", `String (Node_id.unwrap n.id));
    ("role_name", `String n.role_name);
    ...
  ]
```

#### Opaque IDs must expose JSON functions

`Id.Make ()` modules must include `to_yojson` / `of_yojson` in their `.mli` signature so `[@@deriving yojson]` on records/variants can resolve them.

**`id.mli`:**

```ocaml
module type S = sig
  type t
  val wrap : string -> t
  val unwrap : t -> string
  val to_yojson : t -> Yojson.Safe.t
  val of_yojson : Yojson.Safe.t -> (t, string) Result.t
end

module Make () : S
```

**`id.ml`:**

```ocaml
module Make () : S = struct
  type t = string

  let to_yojson x = `String x
  let of_yojson = function
    | `String s -> Ok s
    | _ -> Error "Expected string"

  let wrap x = x
  let unwrap x = x
end
```

#### Test round-trips with derived deserializers

`of_yojson` returns `(t, string) Result.t`. Always test the full round-trip:

```ocaml
let test_json_roundtrip () =
  let wf = { id = Workflow_id.wrap "1"; name = "Test"; status = Draft; nodes = []; edges = [] } in
  let json = workflow_to_yojson wf in
  match workflow_of_yojson json with
  | Ok wf' -> Alcotest.(check bool) "roundtrip" true (equal_workflow wf wf')
  | Error e -> Alcotest.fail ("roundtrip failed: " ^ e)
```

### Exhaustive pattern matching

Never use catch-all patterns when you can enumerate cases. The compiler should warn you when you add a new variant.

**CORRECT:**

```ocaml
let string_of_status = function
  | `Active -> "active"
  | `Inactive -> "inactive"
  | `Banned -> "banned"
```

**WRONG:**

```ocaml
(* AVOID — adding a new variant silently falls through to "unknown" *)
let string_of_status = function
  | `Active -> "active"
  | _ -> "unknown"
```

---

## Module Organization

### One module per concept

Keep modules small and focused. A module should do one thing.

**CORRECT:**

```
user_api.ml       # HTTP handlers for users
order_api.ml      # HTTP handlers for orders
token_manager.ml  # Token lifecycle logic
email_service.ml  # Email sending
```

**WRONG:**

```
api.ml            # 2000-line file with every endpoint
```

### Always write `.mli` files for public APIs

The interface file is the contract. It forces you to think about what to expose and enables faster compilation.

**`pubsub.mli`:**

```ocaml
type t

val create : unit -> t
val subscribe : t -> topic:string -> (message -> unit Lwt.t) -> unit Lwt.t
val broadcast : t -> topic:string -> message -> unit Lwt.t
```

**`pubsub.ml`:**

```ocaml
type t = {
  subscribers : (string, (message -> unit Lwt.t) list) Hashtbl.t;
  mutex : Lwt_mutex.t;
}

let create () = { subscribers = Hashtbl.create 16; mutex = Lwt_mutex.create () }
let subscribe t ~topic f = ...
let broadcast t ~topic msg = ...
```

### Use `include` sparingly

Prefer composition over inheritance. If you `include` a module, you expose everything.

### Packages with sub-libraries must define a main library

If a package has sub-libraries (e.g., `octopus-server.db`, `octopus-server.migrate`), it must also define a **main library** that transitively depends on them. This ensures the VS Code LSP can resolve modules through the parent library's dependency graph.

**CORRECT:**

```dune
; packages/octopus-server/src/dune
(library
 (name octopus_server)
 (public_name octopus-server)
 (modules)                           ; empty library, dependency container
 (libraries dream octopus_core dream-mcp db migrate yojson unix))

(executable
 (public_name octopus-server)
 (name main)
 (package octopus-server)
 (libraries octopus_server))
```

```dune
; packages/octopus-server/test/dune
(test
 (name test_workflow_repo)
 (package octopus-server)
 (libraries octopus_core octopus-server alcotest lwt lwt.unix))
```

**WRONG:**

```dune
; No main library — only executable + sub-libraries
(executable
 (public_name octopus-server)
 (name main)
 (libraries dream octopus_core dream-mcp db yojson unix))
```

```dune
; Tests depend directly on sub-libraries — LSP can't resolve them
(test
 (name test_workflow_repo)
 (libraries octopus_core octopus-server.db alcotest lwt lwt.unix))
```

**Why:** `dune build` can find sub-libraries through internal dependency paths, but the OCaml LSP resolves modules transitively through a parent library. With no parent library, it falls back to the first library in the test's `libraries` list (typically `octopus_core`), which doesn't know about `Db` or `Migrate`.

Think of it like a shopping mall: `dune build` is the building inspector who knows the back hallways, but the LSP is a regular customer who needs a **directory map at the entrance** (the main library) to find any store.

---

## Database (Caqti / SQL)

### Centralize queries in dedicated modules

**CORRECT:**

```ocaml
(* user_queries.ml *)
let get_by_id =
  Caqti_type.(string ->! t4 string string string string)
    {| SELECT id, name, email, status
       FROM users WHERE id = ? |}

let list_all =
  Caqti_type.(unit ->* t4 string string string string)
    {| SELECT id, name, email, status FROM users |}
```

**WRONG:**

```ocaml
(* Inline SQL scattered across handler files *)
let handle_get req =
  let query = Caqti_type.(string ->! ...) "SELECT * FROM users WHERE id = ?" in
  ...
```

### Convert DB results to domain types immediately

Don't let raw tuples leak past the DB layer.

**CORRECT:**

```ocaml
let user_of_row (id, name, email, status) : user =
  { id = Id.User.wrap id
  ; name
  ; email
  ; status
  }
```

---

## Lwt & Concurrency

### Use `Lwt_mutex` for shared mutable state

**CORRECT:**

```ocaml
type registry = {
  items : (string, item) Hashtbl.t;
  lock : Lwt_mutex.t;
}

let register reg key value =
  Lwt_mutex.with_lock reg.lock (fun () ->
    Hashtbl.replace reg.items key value;
    Lwt.return_unit)
```

**WRONG:**

```ocaml
(* Race condition: two concurrent writes may corrupt the hashtbl *)
let register reg key value =
  Hashtbl.replace reg.items key value;
  Lwt.return_unit
```

### Avoid `Lwt_main.run` inside libraries

`Lwt_main.run` belongs at the entry point (`main.ml`). Never call it inside business logic.

---

## Testing

### Pure functions: test directly

```ocaml
let test_validate_email () =
  match Validate.email "not-an-email" with
  | Error msg -> Alcotest.(check string) "invalid email" "invalid email format" msg
  | Ok _ -> Alcotest.fail "expected error"
```

### Lwt functions: use `Lwt_main.run` in tests

```ocaml
let test_fetch_user () =
  Lwt_main.run
    (let* db = Db.connect_test () in
     let* result = User_api.get db (Id.User.wrap "user_1") in
     Alcotest.(check (option ...)) "finds user" (Some expected) result;
     Lwt.return_unit)
```

### Test serialization round-trips

Any type with custom JSON or binary serialization should have a round-trip test.

```ocaml
let test_json_roundtrip () =
  let user = { id = Id.User.wrap "1"; name = "Alice"; status = `Active } in
  let json = user_to_json user in
  let user' = user_of_json json in
  Alcotest.(check bool) "roundtrip" true (User.equal user user')
```

---

## Naming Conventions

| Kind | Convention | Example |
|---|---|---|
| Modules | PascalCase | `User_api`, `Token_manager` |
| Types | snake_case | `user_status`, `connection_info` |
| Values / functions | snake_case | `find_user`, `route_message` |
| Constructors | PascalCase | `Active`, `Banned` |
| Polymorphic variants | backtick + snake_case | `` `Active ``, `` `User_not_found `` |
| IDs | module.t | `Id.User.t`, `Id.Order.t` |
| Lwt functions | suffix with `_lwt` only when ambiguous | `fetch_user` (returns Lwt.t implicitly) |

---

## Anti-Patterns (NEVER do these)

### `Obj.magic`

```ocaml
(* FORBIDDEN — breaks type safety completely *)
let x : string = Obj.magic 42
```

### `assert false` as catch-all

```ocaml
(* FORBIDDEN — use exhaustive patterns or Result.t *)
let string_of_status = function
  | `Active -> "active"
  | `Inactive -> "inactive"
  | _ -> assert false  (* CRASHES if new variant added *)
```

### Global mutable state

```ocaml
(* FORBIDDEN — pass state explicitly or use functors *)
let global_db = ref None
let get_db () = Option.get !global_db
```

### String concatenation for SQL

```ocaml
(* FORBIDDEN — SQL injection risk, no compile-time checking *)
let query id = "SELECT * FROM users WHERE id = '" ^ id ^ "'"
```

### Ignoring Lwt errors

```ocaml
(* FORBIDDEN — swallows failures silently *)
let _ = Lwt.catch (fun () -> do_something ()) (fun _ -> Lwt.return_unit)
```

### Using `=` for structural equality on complex types

```ocaml
(* DANGEROUS — `=` is structural and can throw or loop on cyclic data *)
let users_equal u1 u2 = u1 = u2

(* CORRECT — derive or write explicit equality *)
let users_equal u1 u2 = Id.User.equal u1.id u2.id && String.equal u1.name u2.name
```

---

## Runtime Introspection & Debugging

OCaml is a compiled language with no BEAM-style process introspection. This project provides two mechanisms for inspecting runtime state:

1. **MCP (Model Context Protocol)** — Primary. Exposes tools that LLM agents can discover and invoke.
2. **HTTP debug endpoints** — Fallback. Direct curl access to telemetry data.

### MCP (Model Context Protocol)

The server exposes an MCP endpoint at `/mcp` when started with `ENABLE_MCP=1`:

```bash
ENABLE_MCP=1 make dev
```

**Available MCP tools:**
- `get_server_events` — Retrieve recent telemetry events
- `get_health_status` — Check server health and event counts

These tools are registered in `packages/octopus-server/src/main.ml` via `Dream_mcp.add_tool`. When adding new features, register additional tools so LLM agents can interact with them.

**How to add an MCP tool:**
```ocaml
let setup_mcp () =
  let mcp = Dream_mcp.create () in
  Dream_mcp.add_tool mcp {
    name = "list_workflows";
    description = "List all workflows";
    input_schema = `Assoc [];
    handler = fun _params ->
      let* workflows = Db.list_workflows () in
      Lwt.return_ok (workflows_to_json workflows)
  };
  mcp
```

### HTTP Debug Endpoints (fallback)

When the user asks to check logs and MCP is not available, use the debug endpoints:

```bash
make logs        # Fetches /debug/events and pretty-prints JSON

# Or query directly:
curl -s http://localhost:8000/debug/events | python3 -m json.tool
curl -s http://localhost:8000/debug/health | python3 -m json.tool
curl -s http://localhost:8000/debug/stats | python3 -m json.tool
```

### Telemetry Events

**Every HTTP request is auto-traced** with a unique `req_id`:
- `source: "http"`, `message: "Request started"` — method, path, req_id
- `source: "http"`, `message: "Request completed"` — status, duration_ms, req_id

**Emit telemetry from domain code:**
```ocaml
Octopus_core.Telemetry.info ~source:"workflow_api"
  ~data:[("id", workflow_id); ("name", name)]
  "Created workflow"
```

**The telemetry journal** is a bounded ring buffer (default 2000 events). Old events are overwritten automatically. Safe to call from any Lwt context.

### Debugging workflow

1. **Server not responding?** → `curl http://localhost:8000/health`
2. **Need runtime data?** → MCP `get_server_events` tool (if ENABLE_MCP=1) or `curl /debug/events`
3. **Request failing?** → Filter events by `req_id`
4. **Need to trace a new operation?** → Add `Telemetry.info ~source:"my_feature" ...` and optionally expose an MCP tool

---

## Troubleshooting

### `dune` command not found

**Symptom:** Terminal shows `Command 'dune' not found` when running `dune build`.

**Cause:** The opam environment is not loaded in the current shell session.

**Fix:**
```bash
# One-time fix for current terminal
eval $(opam env)

# Or use make, which handles this automatically
make build
```

**Permanent fix:** Add `eval $(opam env)` to your `~/.bashrc` or `~/.zshrc`.

---

### VS Code shows "No config found for file"

**Symptom:** Red underline in VS Code with message: `No config found for file packages/.../foo.mli. Try calling 'dune build'.`

**Cause:** The OCaml Language Server (LSP) hasn't generated or discovered the build configuration for that file. This often happens after adding a new package or file.

**Fix:**
1. Run `make build` (or `dune build`) in a terminal with opam env loaded
2. In VS Code: `Ctrl+Shift+P` → "OCaml: Restart Language Server"
3. Wait a few seconds for re-indexing

**Note:** The LSP can lag behind the actual `dune build`. If `dune build` passes but the red line persists, it's an LSP issue, not a compilation error.

---

### `Error: Unbound value ( let* )`

**Symptom:** Compilation fails with `Unbound value ( let* )`.

**Cause:** The `let*` syntax for monadic binds requires `open Lwt.Syntax` (for `Lwt.t`) or a custom bind operator.

**Fix:**
```ocaml
(* For Lwt *)
open Lwt.Syntax

let fetch_user db id =
  let* result = Db.query db id in
  Lwt.return_ok result
```

For `Result.t` (not `Lwt.t`), define a custom bind:
```ocaml
let ( let* ) r f = match r with Ok x -> f x | Error e -> Error e

let* user = parse_user json in
let* validated = validate_user user in
...
```

---

### Doc comment syntax error

**Symptom:** Compilation fails inside a `.mli` file with a cryptic syntax error pointing to a doc comment.

**Cause:** The sequence `(*` inside a `(** ... *)` doc comment is interpreted as the start of a nested comment.

**Example that FAILS:**
```ocaml
(** Concepts practiced:
    - Lwt syntax (let*)    <-- FAILS: (* in (let*) starts nested comment
    - Mutable records
*)
```

**Fix:** Avoid `(*` inside doc comments, or rephrase:
```ocaml
(** Concepts practiced: Lwt syntax, mutable records. *)
```

---

### `Sys_error` from `Sys.is_directory`

**Symptom:** `Sys_error("path: No such file or directory")` even though you're checking `Sys.is_directory`.

**Cause:** `Sys.is_directory` raises `Sys_error` if the path does not exist. It does NOT return `false`.

**Fix:** Always check `Sys.file_exists` first:
```ocaml
(* WRONG *)
if Sys.is_directory path then ...   (* raises if path missing *)

(* CORRECT *)
if Sys.file_exists path && Sys.is_directory path then ...
```

---

### `dune test -p` fails on unrelated packages

**Symptom:** `dune test -p octopus-core` fails because of errors in `packages/learn-ocaml/test/dune`.

**Cause:** `dune test -p pkgs` should only run tests for the specified packages, but test stanzas in other packages can still be evaluated during workspace loading.

**Fix:** Use `dune runtest` with explicit directories instead of `dune test -p`:
```bash
# Run tests for specific packages only
dune runtest packages/octopus-core/test packages/octopus-server/test

# Or use the Makefile targets which handle this
make check        # project only
make check.learn  # learn-ocaml only
make check.all    # everything
```

---

### Missing `.mli` causes type leaks

**Symptom:** An opaque ID type like `type t = string` is unexpectedly transparent — other modules can pass a `User_id.t` where a `Task_id.t` is expected.

**Cause:** Without an `.mli` file, the module's types are fully exposed. The `.mli` is the contract that hides implementation details.

**Fix:** Always create a corresponding `.mli` file:
```ocaml
(* id.mli - the contract *)
module type S = sig
  type t              (* abstract - no [= string] *)
  val wrap : string -> t
  val unwrap : t -> string
end

module Make () : S
```

Run `make check` to enforce: it includes an mli-check step.

---

### `Alcotest.test_case` type mismatch with Lwt

**Symptom:** `Alcotest.test_case` expects `unit -> unit`, but your test function returns `unit Lwt.t`.

**Fix:** Wrap Lwt tests with `Lwt_main.run`:
```ocaml
let test_fetch_user () =
  Lwt_main.run
    (let* db = Db.connect_test () in
     let* result = User_api.get db (Id.User.wrap "user_1") in
     Alcotest.(check (option ...)) "finds user" (Some expected) result;
     Lwt.return_unit)

let () =
  Alcotest.run "user_api"
    [
      ("fetch", [
        Alcotest.test_case "get_by_id" `Quick test_fetch_user;
      ]);
    ]
```

---

### `@fmt` is workspace-global

**Symptom:** `dune build @fmt -p octopus-core` still reports formatting issues in `packages/learn-ocaml/`.

**Cause:** The `@fmt` alias checks formatting for ALL source files in the workspace, regardless of `-p` package scoping.

**Fix:** This is expected behavior. Formatting is workspace-wide. Run `dune build @fmt --auto-promote` to fix all files at once.

---

### `dune exec` is slow

**Symptom:** `dune exec octopus-dev -- check` takes 4+ seconds even when the binary is already built.

**Cause:** `dune exec` verifies the binary is up-to-date on every invocation.

**Fix:** Use the direct binary path after building:
```bash
# Instead of:
dune exec octopus-dev -- check

# Use:
_build/default/packages/octopus-dev/bin/main.exe check
```

The Makefile already does this for `make check` / `make check.learn` / `make check.all`.

---

## Code Quality Checklist

Before submitting changes, verify:

1. [ ] `dune build` compiles with **zero warnings**
2. [ ] `dune test` passes
3. [ ] `dune build @fmt` shows no formatting violations
4. [ ] New public modules have `.mli` signatures
5. [ ] No `failwith`, `raise`, or `assert false` without justification
6. [ ] No raw strings used as IDs (use opaque `Id.*` modules)
7. [ ] SQL queries are centralized, not inline-string-concatenated
8. [ ] Mutable state uses `Lwt_mutex` if accessed concurrently
9. [ ] `open` is used sparingly; prefer local `let open Module in` or `Module.(...)`
10. [ ] New features include telemetry events and MCP tools for observability
11. [ ] Packages with sub-libraries define a main library that transitively depends on them

---

## Recommended Reading

- *Real World OCaml* (v2) — https://dev.realworldocaml.org/
- Dune docs — https://dune.readthedocs.io/
- Lwt manual — https://ocsigen.org/lwt/latest/manual/manual
- Caqti docs — https://paurkedal.github.io/ocaml-caqti/
