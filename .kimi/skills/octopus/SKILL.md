---
name: octopus
description: >
  OCaml multi-agent workflow platform using Dream HTTP server, Caqti/PostgreSQL database,
  Lwt concurrency, and Model Context Protocol (MCP). Use when working with octopus-core
  (shared types, telemetry, Id modules), octopus-server (Dream backend, HTTP handlers,
  MCP tools, DB queries), octopus-web (Vite frontend), or dream-mcp (MCP library for Dream).
  Triggers on OCaml files in packages/*, dune/dune-project files, .opam files, Caqti queries,
  Lwt code, Yojson handling, Dream routes, Makefile commands, or when adding features that
  touch multiple packages (types → DB → API → MCP tool → tests).
---

# Octopus Project Skill

## Quick Navigation

Load these references when needed:

- **Adding any new feature** → Read [references/new-feature-checklist.md](references/new-feature-checklist.md)
- **Writing or reviewing OCaml code** → Read [references/coding-conventions.md](references/coding-conventions.md)
- **Adding MCP tools or working with dream-mcp** → Read [references/dream-mcp-guide.md](references/dream-mcp-guide.md)

## Project Structure

| Package | Purpose | Key Files |
|---------|---------|-----------|
| `octopus-core` | Shared library | `types.ml`, `telemetry.ml`, `id.ml` |
| `octopus-server` | Dream backend | `main.ml` (routes, MCP tools), `middleware.ml`, `introspect.ml` |
| `octopus-web` | Vite frontend | Web UI (port 3000) |
| `dream-mcp` | MCP library | `dream_mcp.mli` (tools, SSE routes) |

**Server runs on port 8000.** MCP endpoint at `/mcp` when `ENABLE_MCP=1 make dev`.

## Essential Commands

```bash
# Setup
make init              # First-time setup (deps, build, DB)
make setup             # Quick setup

# Development
make dev               # Start Dream backend (port 8000)
ENABLE_MCP=1 make dev  # Start with MCP endpoint enabled
make dev.web           # Start Vite frontend (port 3000)
make db.up             # Start PostgreSQL (Docker)

# Quality
make check             # Full quality (build + test + format)
make check.fast        # Quick quality (build + warnings)
dune build             # Compile everything — ALWAYS run after changes
dune test              # Run all tests
dune build @fmt --auto-promote   # Format code

# Debug
make logs              # Fetch recent telemetry events
curl -s http://localhost:8000/debug/events | python3 -m json.tool
curl -s http://localhost:8000/debug/health | python3 -m json.tool
```

## Key Workflows

### Adding a New Feature

Always follow [references/new-feature-checklist.md](references/new-feature-checklist.md). The typical flow:

1. Add domain types in `octopus-core`
2. Add centralized DB queries in `octopus-server`
3. Add HTTP handler in `octopus-server`
4. Add MCP tool (if LLM introspection is useful)
5. Add telemetry events
6. Write tests (pure functions + Lwt)
7. Write `.mli` interface file
8. Run `make check`

### Debugging with Telemetry

Every HTTP request is auto-traced. Emit events from domain code:

```ocaml
Octopus_core.Telemetry.info ~source:"workflow_api"
  ~data:[("id", workflow_id); ("name", name)]
  "Created workflow"
```

Inspect live events via MCP `get_server_events` tool or `curl /debug/events`.

### Quality Gate (Before Every Commit)

Run the quality check script or Makefile target:

```bash
make check
# Or use the skill script:
# .kimi/skills/octopus/scripts/quality_check.sh
```

Required: zero warnings, all tests pass, code formatted.

## Critical Conventions

These are the most important rules. See [references/coding-conventions.md](references/coding-conventions.md) for the full list.

- **Error handling:** Use `Result.t` / `Option.t`, never `failwith` or exceptions
- **IDs:** Use `Id.Make ()` opaque modules — never raw strings
- **Lwt:** Use `let*` binds, `Lwt_mutex` for shared state, never `Lwt_main.run` in libraries
- **SQL:** Centralize in dedicated query modules, never string-concatenate
- **Pattern matching:** Exhaustive, no catch-all `_` when variants are enumerable
- **Interfaces:** Write `.mli` files for all public APIs

## Testing

Pure functions: test directly with Alcotest.
Lwt functions: wrap in `Lwt_main.run`.
Serialization: always test round-trips.

```ocaml
let test_json_roundtrip () =
  let user = { id = Id.User.wrap "1"; name = "Alice"; status = `Active } in
  let json = user_to_json user in
  let user' = user_of_json json |> Result.get_ok in
  Alcotest.(check bool) "roundtrip" true (User.equal user user')
```

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Port 8000 in use | `make kill` |
| DB connection failed | `make db.reset` |
| Compilation errors | `make clean && make setup` |
| Test failures | `dune test --force` |
| MCP not working | Ensure `ENABLE_MCP=1` is set when running `make dev` |
| OCaml LSP out of sync | Run `dune build` — LSP lags behind actual build |
| LSP: "Unbound module Db/Migrate" | Package needs a main library. See [references/dune-sub-libraries.md](references/dune-sub-libraries.md) |
