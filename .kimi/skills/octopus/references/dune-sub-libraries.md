# Dune Sub-Libraries and LSP Resolution

## The Problem

When a Dune package has **sub-libraries** (e.g., `octopus-server.migrate`, `octopus-server.db`) but **no main library**:

- `dune build` passes ✅
- `dune test` passes ✅
- VS Code LSP shows **red lines** on sub-library modules ❌

This happens because the OCaml Language Server resolves modules through a **parent library's transitive dependencies**. With no parent library, it falls back to whatever library is listed first in the test's `libraries` — which typically doesn't know about the sub-libraries.

## The Fix

Create a **main library** for the package (even if empty) that transitively depends on all sub-libraries. Have tests depend on the **main library**, not directly on sub-libraries.

### Before (broken LSP)

```dune
; packages/octopus-server/src/dune
(executable
 (public_name octopus-server)
 (name main)
 (package octopus-server)
 (libraries dream octopus_core dream-mcp db yojson unix))
```

```dune
; packages/octopus-server/test/dune
(test
 (name test_workflow_repo)
 (package octopus-server)
 (libraries octopus_core octopus-server.db alcotest lwt lwt.unix))
```

```ocaml
(* test_workflow_repo.ml — LSP shows red line here *)
module Repo = Db.Workflow_repo
```

### After (LSP works)

```dune
; packages/octopus-server/src/dune
(library
 (name octopus_server)
 (public_name octopus-server)
 (modules)              ; empty library — just a dependency container
 (libraries
  dream
  octopus_core
  dream-mcp
  db
  migrate
  yojson
  unix))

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

```ocaml
(* test_workflow_repo.ml — LSP resolves Db correctly *)
module Repo = Db.Workflow_repo
```

## Why This Works

| Approach | Compilation | LSP Resolution |
|---|---|---|
| Test depends directly on sub-library (`octopus-server.db`) | ✅ Works | ❌ Fails — no parent library to inherit from |
| Test depends on main library (`octopus-server`) | ✅ Works | ✅ Works — main library transitively provides `Db` |

The empty `(modules)` library has zero code but carries the full dependency graph. The LSP walks this graph to find `Db`, `Migrate`, and any future sub-libraries.

## When to Apply This Pattern

Apply this pattern **every time** you create a new package with sub-libraries:

```text
packages/my-package/
├── src/
│   ├── dune              ← define main library + executable here
│   ├── main.ml           ← thin executable entry point
│   ├── feature_a/
│   │   └── dune          ← sub-library: my-package.feature-a
│   └── feature_b/
│       └── dune          ← sub-library: my-package.feature-b
└── test/
    └── dune              ← depend on my-package, not my-package.feature-a
```

## Checklist

- [ ] Main library defined in `src/dune` with `(modules)` (empty)
- [ ] Main library `libraries` includes all sub-libraries
- [ ] Executable depends on main library, not directly on sub-libraries
- [ ] Tests depend on main library, not directly on sub-libraries
- [ ] `rm -rf _build && make build` to regenerate LSP index
- [ ] Restart LSP: `Ctrl+Shift+P` → "OCaml: Restart Language Server"

## See Also

- [`docs/troubleshooting/general.md`](../../../docs/troubleshooting/general.md) — Full troubleshooting guide
- [Dune library documentation](https://dune.readthedocs.io/en/stable/concepts.html#library)
