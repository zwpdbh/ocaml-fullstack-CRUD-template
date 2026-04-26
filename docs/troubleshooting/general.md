# Troubleshooting

A running list of issues we've hit while building Octopus and their solutions.

---

## Table of Contents

1. [Environment & Shell](#environment--shell)
2. [VS Code & LSP](#vs-code--lsp)
3. [Compilation Errors](#compilation-errors)
4. [Testing](#testing)
5. [Dune Workspace Behavior](#dune-workspace-behavior)
6. [Formatting](#formatting)
7. [Documentation Comments](#documentation-comments)
8. [Performance](#performance)

---

## Environment & Shell

### `dune` not found

```
$ dune build
Command 'dune' not found, but can be installed with:
sudo apt install ocaml-dune
```

**Cause:** Opam environment variables (`PATH`, `OCAML_TOPLEVEL_PATH`, etc.) are not loaded in the current shell.

**Fix:**
```bash
eval $(opam env)
dune build
```

**Or use `make build`** which handles this automatically:
```bash
make build
```

**Permanent fix:**
```bash
echo 'eval $(opam env)' >> ~/.bashrc
```

---

## VS Code & LSP

### "No config found for file ... Try calling 'dune build'"

Red underline in VS Code on a `.ml` or `.mli` file.

**Cause:** The OCaml Language Server hasn't generated or discovered the build configuration for that file. Common triggers:
- Added a new package to the workspace
- Added a new file to an existing package
- Opened a file before running `dune build`

**Fix:**
1. Run `make build` in a terminal
2. Restart the LSP server: `Ctrl+Shift+P` → "OCaml: Restart Language Server"
3. Wait 5–10 seconds for re-indexing

**Important:** If `make build` passes but the red line persists, it's an LSP lag issue, not a real compilation error. The LSP can be 10–30 seconds behind `dune build`.

---

### "Unbound module X" — build passes, LSP shows red lines

`dune build` succeeds but VS Code underlines a module as unbound. This is an LSP/merlin resolution issue, not a compilation error.

**Symptom:** `Lwt_main` is unbound in `packages/octopus-core/test/test_telemetry.ml`, but `Lwt_main` resolves fine in `packages/octopus-server/test/test_migrate.ml`. Both test dune files list `lwt lwt.unix`.

**Root cause:** The parent library (`octopus_core`) only declared `lwt` as a dependency. It did not declare `lwt.unix`. Since `test_migrate` depends on `octopus-server.migrate` (which declares both `lwt` and `lwt.unix`), it inherits `lwt.unix` transitively. `test_telemetry` directly lists `lwt.unix` in its test dune, but dune's merlin/LSP integration sometimes fails to resolve direct test-only dependencies when the parent library doesn't transitively include them.

**Fix:** Add the sub-library to the parent library's `dune` file so it becomes a proper transitive dependency:

```diff
 ; packages/octopus-core/src/dune
 (library
  (name octopus_core)
  (public_name octopus-core)
- (libraries atdgen-runtime lwt yojson unix))
+ (libraries atdgen-runtime lwt lwt.unix yojson unix))
```

Then rebuild:
```bash
rm -rf _build && make build
```

**Rule of thumb:** If a test file uses a module from a library (e.g., `lwt.unix`), ensure the library under test (`octopus_core` in `src/dune`) transitively depends on it. Don't rely on the test dune's direct `(libraries ...)` list alone for LSP resolution.

---

### "Unbound module X" — sub-libraries with no parent library

`dune build` and `dune test` pass, but VS Code shows red lines on modules from sub-libraries (e.g., `Migrate`, `Db`).

**Symptom:** `Db` is unbound in `packages/octopus-server/test/test_workflow_repo.ml`, and `Migrate` is unbound in `packages/octopus-server/test/test_migrate.ml`. Both test dune files directly list the sub-libraries (`octopus-server.db`, `octopus-server.migrate`).

**Root cause:** The `octopus-server` package had **no main library** — only an executable (`src/main.ml`) plus sub-libraries (`src/migrate/`, `src/db/`). The VS Code LSP resolves modules through a parent library's transitive dependencies. With no parent library, it falls back to `octopus_core` (the first library in the test's `libraries` list), which doesn't know about `Db` or `Migrate`.

**Analogy:** Imagine `octopus-server` is a shopping mall. It has a security guard at the entrance (`main.ml` — the executable) and several stores inside (`migrate` = coffee shop, `db` = bookstore). But there is **no mall directory map** at the entrance.

- The building inspector (`dune build`) walks through the back hallways, checks every store, and confirms everything is fine.
- A regular customer (VS Code LSP) walks in and asks: *"Where is the bookstore?"* The security guard shrugs — he only knows about the entrance. The customer gives up and puts a **"Store Not Found"** sign on the door (red underline).

The fix is to build a **directory map** (an empty main library) at the entrance that points to every store. Now the customer can find any store instantly.

**Fix:** Create a main `octopus-server` library that transitively depends on all sub-libraries. Have the executable and tests depend on that library instead of directly on sub-libraries.

Before:
```dune
; packages/octopus-server/src/dune
(executable
 (public_name octopus-server)
 (name main)
 (libraries dream octopus_core dream-mcp db yojson unix))
```

```dune
; packages/octopus-server/test/dune
(test
 (name test_workflow_repo)
 (libraries octopus_core octopus-server.db alcotest lwt lwt.unix))
```

After:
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
 (libraries octopus_core octopus-server alcotest lwt lwt.unix))
```

**Rule of thumb:** Every package that has sub-libraries should also define a main library (even if empty) that depends on them. Tests should depend on the main library, not directly on sub-libraries. This ensures the LSP can resolve all modules transitively.

Then rebuild:
```bash
rm -rf _build && make build
```

---

## Compilation Errors

### `Unbound value ( let* )`

```
Error: Unbound value ( let* )
```

**Cause:** `let*` is syntax sugar for monadic bind. It requires the bind operator to be in scope.

**For Lwt:**
```ocaml
open Lwt.Syntax

let fetch_user db id =
  let* result = Db.query db id in
  Lwt.return_ok result
```

**For `Result.t` (non-Lwt):**
```ocaml
let ( let* ) r f = match r with Ok x -> f x | Error e -> Error e

let parse_and_validate json =
  let* user = parse_user json in
  let* validated = validate_user user in
  Ok validated
```

**For tests that mix both:**
```ocaml
(* In a test file using Result.t, not Lwt.t *)
let ( let* ) r f = match r with Ok x -> f x | Error e -> Alcotest.fail e
```

---

### `Sys_error` from `Sys.is_directory`

```ocaml
if Sys.is_directory path then ...
(* Sys_error("path: No such file or directory") *)
```

**Cause:** `Sys.is_directory` raises if the path does not exist. It does not return `false`.

**Fix:** Guard with `Sys.file_exists`:
```ocaml
if Sys.file_exists path && Sys.is_directory path then ...
```

---

### Missing `.mli` causes type leaks

Without an `.mli`:
```ocaml
(* id.ml - no corresponding id.mli *)
module Make () = struct
  type t = string   (* transparent! *)
  let wrap x = x
end
```

Any module can now pass a `User_id.t` where a `Task_id.t` is expected because both are just `string`.

**Fix:** Create the `.mli` with an abstract type:
```ocaml
(* id.mli *)
module type S = sig
  type t              (* no [= string] here *)
  val wrap : string -> t
  val unwrap : t -> string
end

module Make () : S
```

**Enforcement:** `make check` runs an mli-check step that fails if any `.ml` file lacks a corresponding `.mli`.

---

### `ppx_deriving_yojson` not found

```
Error: Library "ppx_deriving_yojson" not found.
```

**Cause:** The PPX dependency is declared in `dune` but not installed via opam.

**Fix:** Either install it:
```bash
opam install ppx_deriving_yojson
```

Or remove it from the `dune` file if you're writing JSON encoding/decoding manually (as in the `learn-ocaml` exercises).

---

## Testing

### `Alcotest.test_case` expects `unit -> unit`

```
Error: test_create has type unit -> unit Lwt.t
       but an expression was expected of type unit -> unit
```

**Fix:** Wrap Lwt tests with `Lwt_main.run`:
```ocaml
let test_create () =
  Lwt_main.run
    (let t = Telemetry.create ~max_events:10 () in
     let* count = Telemetry.count t in
     Alcotest.(check int) "initial count" 0 count;
     Lwt.return_unit)
```

For non-Lwt tests that return `Result.t`, use a custom `let*` that calls `Alcotest.fail` on error:
```ocaml
let ( let* ) r f = match r with Ok x -> f x | Error e -> Alcotest.fail e

let test_claim () =
  let* s1 = Node_state.claim_by_human Vacant ~user:"alice" in
  Alcotest.(check bool) "claimed" true (Node_state.is_human_driven s1);
  ()
```

---

## Dune Workspace Behavior

### `dune test -p` fails on unrelated packages

```bash
$ dune test -p octopus-core
Error: Library "learn_ocaml" not found.
File "packages/learn-ocaml/test/dune", line 4, ...
```

**Cause:** `dune test -p pkgs` sometimes evaluates test stanzas in other packages during workspace loading, even though it shouldn't run them.

**Fix:** Use `dune runtest` with explicit directories:
```bash
dune runtest packages/octopus-core/test packages/octopus-server/test
```

Or use the Makefile targets which handle scoping:
```bash
make check        # project packages only
make check.learn  # learn-ocaml only
make check.all    # everything
```

---

## Formatting

### `@fmt` checks all files, not just selected packages

```bash
$ dune build @fmt -p octopus-core
# Still reports formatting issues in packages/learn-ocaml/
```

**Cause:** `@fmt` is a workspace-global alias. The `-p` flag does not scope formatting to specific packages.

**Fix:** This is expected. Formatting is workspace-wide. Run:
```bash
dune build @fmt --auto-promote
```

---

## Documentation Comments

### Syntax error inside `.mli` doc comment

```ocaml
(** Concepts practiced:
    - Lwt syntax (let*)    <-- COMPILE ERROR
    - Mutable records
*)
```

**Cause:** Inside `(** ... *)`, the sequence `(*` is interpreted as the start of a nested comment. The parser then gets confused by the trailing `*)`.

**Fix:** Avoid `(*` sequences inside doc comments:
```ocaml
(** Concepts practiced: Lwt syntax, mutable records. *)
```

Or use the `{ul ...}` / `{li ...}` ocamldoc syntax carefully, but avoiding `(*` is simpler.

---

## Performance

### `dune exec` is slow

```bash
$ time dune exec octopus-dev -- check-project
real    0m4.360s
```

**Cause:** `dune exec` verifies the binary is up-to-date on every invocation, adding ~3–4 seconds of overhead.

**Fix:** Use the direct binary path after building:
```bash
_build/default/packages/octopus-dev/bin/main.exe check-project
```

The Makefile already does this for `make check` / `make check.learn` / `make check.all`.

---

## See Also

- [`AGENTS.md`](../AGENTS.md) — Full coding conventions and design principles
- [`learn-from-best.md`](./learn-from-best.md) — Design vision and feature roadmap
- [`type-driven-scenarios.md`](./type-driven-scenarios.md) — Type-modelled user scenarios
