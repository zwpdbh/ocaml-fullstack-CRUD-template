# Octopus — OCaml Rewrite

A compile-time-correctness-first reimagining of the [Octopus Umbrella](https://github.com/octopus-umbrella/octopus_umbrella) multi-agent workflow orchestrator, ported from Elixir to OCaml.

> **Goal adjustment**: We do **not** aim for a 1:1 mimic of the Elixir/OTP runtime. Elixir's supervision trees, GenServers, and hot-restart capabilities are replaced with OCaml's strengths: a rock-solid type system, algebraic data types, and type-safe protocols. Runtime failure recovery is explicitly out of scope for this first iteration.

---

## Philosophy

| Elixir OTP | OCaml Equivalent (This Project) |
|---|---|
| Supervision trees & let-it-crash | Compile-time correctness via static types; runtime failures are acknowledged and not recovered |
| GenServer processes | Plain functions, `Lwt` promises, and in-memory refs/agents |
| Phoenix PubSub | Lightweight `Lwt`-stream based pub/sub or direct callback routing |
| Protobuf + dynamic JSON | `atd` — statically-generated JSON codecs with zero runtime surprises |
| Phoenix LiveView (server-rendered reactive UI) | Decoupled native GUI / TUI client talking to a JSON + WebSocket API |
| Ecto changesets | `caqti` typed queries + explicit domain validation functions |

---

## Technology Stack

| Concern | Choice | Rationale |
|---|---|---|
| **Build system** | `dune` (3.21+) | Standard, fast, excellent monorepo support |
| **Web framework** | `dream` | Modern, ergonomic, ships with typed routers and WebSocket support |
| **Concurrency** | `lwt` | Standard cooperative threading; sufficient without OTP |
| **Database (server)** | `caqti` + `caqti-driver-postgresql` | Type-safe, generic SQL interface |
| **Database (client)** | `caqti` + `caqti-driver-sqlite3` | Same interface for local persistence |
| **Protocol / JSON** | `atd` | Define types once, get statically-checked JSON encoders/decoders |
| **Web frontend** | `melange` + `reason-react` | Compile OCaml/Reason to JS; type-safe React |
| **GUI (client)** | `lablgtk3` (primary) or `nottui`+`lwd` (TUI fallback) | Native GTK3 bindings are mature; TUI is a lighter alternative |
| **CLI args** | `cmdliner` | Type-safe, composable command-line interfaces |
| **LLM subprocesses** | `Lwt_process` | Non-blocking process management |
| **Testing** | `alcotest` | Standard OCaml testing framework |

---

## Package Layout

The project is a `dune` monorepo with four main packages, loosely mirroring the original umbrella apps:

```
octopus/
├── dune-project
├── octopus.opam                    # Meta-package (optional)
├── packages/
│   ├── octopus-core/               # Shared types, protocols, domain logic
│   │   ├── src/
│   │   │   ├── protocol.atd        # atd schema: messages, events, agent_config
│   │   │   ├── types.ml            # Domain types (workflow, node, edge, agent_state)
│   │   │   ├── id.ml               # Opaque ID types (workflow_id, node_id, etc.)
│   │   │   └── validate.ml         # Pure validation functions
│   │   └── test/
│   │       └── test_protocol.ml
│   │
│   ├── octopus-server/             # HTTP + WebSocket hub (replaces Phoenix octopus app)
│   │   ├── src/
│   │   │   ├── main.ml             # Entry point: Dream.run
│   │   │   ├── router.ml           # Route definitions (REST + WebSocket)
│   │   │   ├── middleware.ml       # Auth, logging, CORS
│   │   │   ├── db.ml               # Caqti connection pool
│   │   │   ├── sql/                # Hand-written SQL files
│   │   │   ├── workflow_api.ml     # CRUD for workflows, nodes, edges
│   │   │   ├── chat_api.ml         # Message sending, threading, receipts
│   │   │   ├── agent_ws.ml         # WebSocket handler for external agents
│   │   │   ├── pubsub.ml           # In-memory Lwt-based pub/sub (replaces Phoenix.PubSub)
│   │   │   ├── token_manager.ml    # Token lifecycle (pending → active → revoked)
│   │   │   └── mcp_server.ml       # MCP server bridge (replaces Hermes MCP)
│   │   └── test/
│   │       └── test_workflow_api.ml
│   │
│   ├── octopus-gui/                # Desktop client (replaces octopus_cli escript)
│   │   ├── src/
│   │   │   ├── main.ml             # Entry point
│   │   │   ├── config.ml           # CLI args + env parsing (cmdliner)
│   │   │   ├── connection.ml       # WebSocket client lifecycle
│   │   │   ├── dashboard.ml        # GTK3 dashboard / or TUI main screen
│   │   │   ├── chat_view.ml        # Chat pane widget
│   │   │   ├── workflow_browser.ml # Workflow list & selector
│   │   │   ├── llm_session.ml      # Spawns kimicli / claude subprocesses
│   │   │   ├── mcp_bridge.ml       # MCP client bridge to server
│   │   │   └── local_db.ml         # SQLite persistence for saved connections
│   │   └── test/
│   │       └── test_connection.ml
│   │
│   ├── octopus-web/                # Browser frontend (Melange + ReasonReact)
│   │   ├── App.re                  # Root React component
│   │   ├── Router.re               # Hash-based URL router
│   │   ├── Layout.re               # Page shell with sidebar nav
│   │   ├── Home.re                 # Dashboard landing page
│   │   ├── WorkflowList.re         # Workflow grid / list view
│   │   ├── WorkflowEditor.re       # Workflow canvas editor
│   │   ├── ChatView.re             # Per-node chat interface
│   │   ├── components/             # Reusable UI components
│   │   ├── styles.css              # Global styles
│   │   └── dune                    # Melange emit stanza
│   │
│   └── octopus-e2e/                # Integration tests
│       └── test/
│           └── test_agent_chat.ml
│
├── migrations/                     # SQL migrations (can be run via caqti or sqlite3 CLI)
│   ├── 001_create_workflows.sql
│   ├── 002_create_nodes.sql
│   ├── 003_create_messages.sql
│   └── ...
│
├── scripts/
│   └── run_dune.py                 # Optional wrapper for AI agent builds
│
└── docs/
    └── introduction.md             # This file
```

---

## Key Design Differences from Elixir

### 1. No Supervision Trees

In the Elixir version, every workflow spawns an `AgentSupervisor` under a `DynamicSupervisor`, and each node spawns an `Agent` + `AgentProxy` pair. In OCaml, we forego this tree entirely:

- **Agent state** lives in a simple `Workflow_id.t -> (Node_id.t, Agent_state.t) Hashtbl.t` ref, protected by `Lwt_mutex` if concurrent mutation is needed.
- **WebSocket connections** are handled directly by `dream`. Each agent connection is just an `Lwt` promise reading/writing frames.
- **No restart-on-crash**: if a connection dies, it dies. The GUI can reconnect manually or via a simple retry loop.

### 2. Pub/Sub Simplified

Replace `Phoenix.PubSub` with a tiny in-memory registry:

```ocaml
(* pubsub.ml — server-side *)
type t = {
  subscribers : (string, (Atd.Protocol.message -> unit) list) Hashtbl.t;
  mutex : Lwt_mutex.t;
}

val subscribe : t -> topic:string -> (Atd.Protocol.message -> unit Lwt.t) -> unit Lwt.t
val broadcast : t -> topic:string -> Atd.Protocol.message -> unit Lwt.t
```

Topics follow the same pattern as the Elixir version (`workflow:{id}`, `agent:{node_id}`, `inbox:{node_id}`).

### 3. Type-Safe Protocols via `atd`

Instead of Protobuf + hand-rolled JSON, we define the wire format once:

```json
{
  "message": {
    "id": "msg_abc123",
    "workflow_id": "wf_xyz",
    "node_id": "node_1",
    "source_node_id": "node_2",
    "content": "hello",
    "parent_message_id": null,
    "client_ref": "ref_42",
    "inserted_at": "2024-01-01T00:00:00Z"
  }
}
```

```ocaml
(* protocol.atd *)
type message_id = string wrap <ocaml module="Id.Message">
type workflow_id = string wrap <ocaml module="Id.Workflow">
type node_id = string wrap <ocaml module="Id.Node">

type message = {
  id : message_id;
  workflow_id : workflow_id;
  node_id : node_id;
  source_node_id : node_id;
  content : string;
  parent_message_id : message_id option;
  client_ref : string option;
  inserted_at : string;
}

type agent_event = [
  | Message of message
  | AgentTyping of node_id
  | DeliveryReceived of message_id
  | ForceDisconnect
]
```

Running `atdgen -t protocol.atd` generates `protocol_t.ml` (types) and `protocol_j.ml` (JSON codecs). Any protocol mismatch becomes a compile error.

### 4. Clients: Web + Native GUI

The Elixir `octopus_cli` escript is split into two client packages:

**`octopus-web` — Browser frontend (Melange + ReasonReact)**
- Hash-based routing (`#/workflows`, `#/workflows/{id}`)
- ReasonReact components with JSX
- Vite dev server for hot reload
- Compiles to ES modules via Melange
- Communicates with the server via REST API (and later WebSocket)

**`octopus-gui` — Desktop client (lablgtk3 or nottui)**
- **Primary**: `lablgtk3` application with a multi-pane window:
  - Left sidebar: workflow list + saved connections
  - Center: chat view (per-node, with threading)
  - Right panel: agent status, LLM controls, task board mini-view
- **Alternative**: `nottui` + `lwd` terminal UI for users who prefer a terminal-based workflow.

Both clients communicate with the server via the **same API** that external LLM agents use, ensuring dogfooding.

### 5. Database Access

Elixir's Ecto is replaced by `caqti` with explicit SQL. We retain the same PostgreSQL schema but express queries directly:

```ocaml
let get_messages_by_node ~workflow_id ~node_id =
  let query =
    Caqti_type.(tup2 string string ->* t4 string string string (option string))
    {| SELECT id, content, source_node_id, parent_message_id
       FROM messages
       WHERE workflow_id = ? AND node_id = ?
       ORDER BY inserted_at ASC
    |}
  in
  fun (module Db : Caqti_lwt.CONNECTION) ->
    Db.collect_list query (workflow_id, node_id)
```

For compile-time SQL checking, consider layering `caqti-type-static` or `ppx_rapper` later.

---

## Data Flow

```
User interacts with octopus-web (browser)  or  octopus-gui (GTK3/TUI)
           │                                        │
           ▼                                        ▼
   +-------------------+                   +-------------------+
   |  HTTP / REST      |                   |  WebSocket client |  <-- octopus-gui/src/connection.ml
   |  (React + Vite)   |                   +-------------------+
   +-------------------+                          │
           │                                      ▼
           ▼                               +-------------------+
   +-------------------+                   |  Dream WebSocket  |  <-- octopus-server/src/agent_ws.ml
   |  Dream HTTP       |                   +-------------------+
   |  (REST API)       |                          │
   +-------------------+                          ▼
           │                               +-------------------+        +------------------+
           ▼                               |  Router / Handler |  --->  |  PubSub (in-mem) |  <-- octopus-server/src/pubsub.ml
   +-------------------+                   +-------------------+        +------------------+
   |  Router / Handler |                          │                             │
   +-------------------+                          ▼                             ▼
           │                               +-------------------+        +------------------+
           ▼                               |  Caqti / Postgres |        |  Other WS clients|
   +-------------------+                   +-------------------+        +------------------+
   |  Caqti / Postgres |                          │
   +-------------------+                          ▼
           │                               +-------------------+
           ▼                               |  LLM subprocess   |  <-- octopus-gui/src/llm_session.ml
   +-------------------+                   |  (kimi / claude)  |
   |  Static assets    |                   +-------------------+
   +-------------------+
```

The server is the **single source of truth** for workflow graphs, messages, and tokens. Both the web UI and the GUI are agent clients with rich interfaces.

---

## Suggested Implementation Order

1. **`octopus-core`** — Define `protocol.atd`, ID modules, and shared domain types.
2. **`octopus-server` skeleton** — `dream` hello-world with routing middleware.
3. **Database layer** — Port the core PostgreSQL schema; write `caqti` queries for workflows, nodes, messages.
4. **REST API** — Workflow CRUD, chat message POST, task board endpoints.
5. **In-memory PubSub** — Implement `pubsub.ml` with `Lwt` streams.
6. **WebSocket agent channel** — Connect/disconnect, message routing, history replay.
7. **`octopus-gui` skeleton** — `lablgtk3` hello-world or `nottui` hello-world.
8. **GUI connection manager** — WebSocket client, saved connections in SQLite.
9. **GUI chat view** — Render messages, send messages, thread display.
10. **LLM integration** — Spawn `kimi`/`claude` via `Lwt_process`, pipe I/O through WebSocket.
11. **MCP bridge** — Port the MCP server/client logic from the Elixir `hermes_mcp` usage.
12. **E2E tests** — Spin up server + GUI headlessly, simulate agent chat.

---

## Open Questions

1. **GUI toolkit**: Should we commit to `lablgtk3` for true native GUI, or start with `nottui`+`lwd` for faster iteration in the terminal?
2. **Auth**: Port the GitHub OAuth + local auth from the Elixir version, or simplify to token-based auth only for the first pass?
3. **Workflow editor**: The original uses React Flow embedded in LiveView. In the OCaml GUI, do we implement a custom graph editor with `GooCanvas` (GTK) or simplify to a text-based DAG representation (e.g., DOT / YAML) for v1?

---

## References

- Original: `/home/zw/code/elixir_programming/octopus_umbrella`
- Example dune monorepo: `/home/zw/code/ocaml_programming/examples/resync`
- `dream` docs: https://aantron.github.io/dream/
- `atd` docs: https://atd.readthedocs.io/
- `caqti` docs: https://paurkedal.github.io/ocaml-caqti/
- `lablgtk3` docs: https://garrigue.github.io/lablgtk/
- `nottui` + `lwd`: https://ocaml.org/p/nottui, https://github.com/let-def/lwd
