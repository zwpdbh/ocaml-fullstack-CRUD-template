# Octopus OCaml — Setup Guide

A step-by-step guide to getting the Octopus OCaml project running on your machine.

> **New to OCaml?** Don't worry — this guide explains not just *what* to run, but *why*.

---

## Table of Contents

1. [Quick Start (I know what I'm doing)](#quick-start)
2. [Prerequisites](#prerequisites)
3. [Understanding OCaml Tooling](#understanding-ocaml-tooling)
4. [Step-by-Step Setup](#step-by-step-setup)
5. [Verify Your Setup](#verify-your-setup)
6. [Development Workflow](#development-workflow)
7. [Editor Setup](#editor-setup)
8. [Troubleshooting](#troubleshooting)

---

## Quick Start

If you already have `opam`, `docker`, and the system C libraries installed:

```bash
git clone <repo-url> octopus
cd octopus
make doctor    # Check your system
make init      # Install deps, build, start database
make test      # Verify everything works
```

Done! 🎉

---

## Prerequisites

Before running `make init`, you need three categories of software installed.

### 1. System Package Manager Dependencies

These are C libraries that OPAM packages (like `caqti-driver-postgresql`) need to compile.

**macOS (Homebrew):**
```bash
brew install postgresql sqlite3 pkg-config
```

**Debian / Ubuntu:**
```bash
sudo apt update
sudo apt install -y libpq-dev libsqlite3-dev pkg-config
```

**Arch Linux:**
```bash
sudo pacman -S postgresql-libs sqlite pkgconf
```

**Fedora:**
```bash
sudo dnf install postgresql-devel sqlite-devel pkgconf-pkg-config
```

> **Why?** OCaml packages that bind to C libraries (PostgreSQL client, SQLite, GTK, etc.) need the C headers (`*.h` files) to compile. Unlike Elixir hex packages, which are pure code, many OCaml packages contain C stubs.

### 2. Docker

We use Docker to run PostgreSQL for local development.

- **Install:** https://docs.docker.com/get-docker/
- **Verify:** `docker ps` should work without `sudo`

### 3. OPAM (OCaml Package Manager)

OPAM is to OCaml what Mix is to Elixir — but it also manages the compiler itself.

**Install:**
```bash
# macOS / Linux
bash -c "sh <(curl -fsSL https://raw.githubusercontent.com/ocaml/opam/2.1.6/shell/install.sh)"

# Or use your package manager:
# brew install opam
# apt install opam
```

**Initialize OPAM (first time only):**
```bash
opam init --disable-sandboxing  # --disable-sandboxing needed in some CI/Docker environments
eval $(opam env)
```

> **What does `eval $(opam env)` do?** It updates your shell's `PATH` to include the currently active OPAM switch's `bin/` directory. This is where `dune`, `ocamlformat`, `ocamlc`, etc. live. You'll need to run this in every new terminal, or add it to your shell profile.

---

## Understanding OCaml Tooling

If you're coming from Elixir, here's the mental model:

| Elixir | OCaml Equivalent | What it does |
|---|---|---|
| `mix` | `dune` | Build system, test runner, formatter driver |
| `hex` | `opam` | Package manager |
| `iex` | `utop` / `ocaml` | Interactive REPL |
| `mix format` | `dune build @fmt` | Code formatting |
| `mix deps.get` | `opam install . --deps-only` | Install dependencies |
| `mix test` | `dune test` | Run tests |
| `mix compile` | `dune build` | Compile the project |

### OPAM Switches

An OPAM switch is an **isolated OCaml environment** — like a Python virtualenv, but it includes the OCaml compiler itself.

You can have multiple switches:
```bash
opam switch list          # See all switches
opam switch create myproj 5.4.0   # Create a new switch with OCaml 5.4.0
opam switch myproj        # Activate a switch
eval $(opam env)          # Update PATH for the active switch
```

**For this project, you can use any switch with OCaml >= 5.0.** The Makefile detects your environment automatically — even if you forget `eval $(opam env)`, it falls back to `opam exec -- dune`.

---

## Step-by-Step Setup

### Step 1: Clone the repository

```bash
git clone <repo-url> octopus
cd octopus
```

### Step 2: Check your system

```bash
make doctor
```

This script checks for:
- OCaml compiler (`ocaml`)
- Dune build system (`dune`)
- Formatting tool (`ocamlformat`)
- C libraries (`libpq`, `sqlite3`)
- Docker
- Optional: Git, VS Code, LSP server

**Example output:**
```
🔍 Octopus System Diagnostic
============================
Core OCaml tooling:
✅ opam package manager (2.4.1)
✅ OCaml compiler (5.4.0) (found via opam — run 'eval $(opam env)' to add to PATH)
✅ Dune build system (3.21.1)
✅ ocamlformat (0.28.1)
...
🎉 All checks passed! Run 'make init' to get started.
```

If you see red ❌ marks, follow the suggested commands to install what's missing, then run `make doctor` again.

### Step 3: Initialize the project

```bash
make init
```

This does four things:

1. **Runs `make doctor`** — Aborts if your system isn't ready
2. **Installs OPAM dependencies** — Reads `dune-project` → generates `.opam` files → installs them
3. **Builds the project** — `dune build` compiles everything
4. **Starts the database** — Runs PostgreSQL in Docker and applies migrations

**What happens under the hood:**
```bash
# 1. Check system
bash scripts/check-sysdeps.sh

# 2. Install deps
opam install . --deps-only --yes

# 3. Build
dune build

# 4. Database
docker run -d --name octopus-db -p 5432:5432 postgres:15-alpine
# (migrations run once we have a migration runner)
```

> **First run will take a few minutes** if your OPAM switch doesn't yet have `dream`, `caqti`, `atdgen`, etc. Subsequent runs are fast because OPAM caches compiled packages globally.

### Step 4: Verify everything works

```bash
make test
```

You should see:
```
🧪 Running tests...
Test Successful in 0.000s. 4 tests run.
✅ Tests passed
```

---

## Verify Your Setup

Run these commands to confirm your environment is healthy:

```bash
make doctor     # System diagnostic
make build      # Compile everything
make test       # Run all tests
make format.check  # Verify code formatting
```

All should pass with green checkmarks.

---

## Development Workflow

### Daily commands

```bash
# Start the backend server (also starts DB if needed)
make dev

# Start the web frontend dev server
make dev.web

# Start the GUI client
make dev.cli

# Build the web frontend
make build.web

# Run tests
make test

# Run tests in watch mode (re-runs on file changes)
make test.watch

# Format code before committing
make format

# Full quality check (format + warnings + tests)
make precommit
```

### Adding a new OPAM dependency

1. Edit `dune-project` and add the package to the `(depends ...)` list
2. Run:
   ```bash
   dune build        # Regenerates .opam files
   opam install . --deps-only
   ```

### Introspection & Runtime Observability

Unlike Elixir/BEAM, OCaml doesn't have built-in process introspection. This project provides two mechanisms for inspecting runtime state:

#### MCP (Model Context Protocol) — Primary

Start the server with MCP enabled so LLM agents can discover and invoke tools:

```bash
ENABLE_MCP=1 make dev
```

This exposes `/mcp/sse` and `/mcp/messages` endpoints. The MCP server provides tools like `get_server_events` and `get_health_status`.

#### HTTP Debug Endpoints — Fallback

Direct curl access when MCP is not available:

```bash
# Recent system events (last 50 by default)
curl -s http://localhost:8000/debug/events | python3 -m json.tool

# Recent events with custom limit
curl -s "http://localhost:8000/debug/events?limit=10" | python3 -m json.tool

# Extended health check (uptime, events recorded)
curl -s http://localhost:8000/debug/health | python3 -m json.tool

# Simple counters
curl -s http://localhost:8000/debug/stats | python3 -m json.tool
```

#### Telemetry Events

Every HTTP request is automatically traced with a unique `req_id`, timing, and logged to the in-memory event journal. Domain events can be recorded from any module:

```ocaml
Octopus_core.Telemetry.info ~source:"workflow_api"
  ~data:[("id", "wf_1"); ("name", "Customer Bot")]
  "Created workflow"
```

The event journal is a bounded ring buffer (default 2000 events) — old events are overwritten automatically.

### Working on the web frontend

The web frontend is a **Melange** project that compiles Reason/OCaml to JavaScript.

**Install npm dependencies (one time):**
```bash
npm install        # Run from project root
```

**Build the frontend:**
```bash
make build.web     # Compiles .re files to JS via Melange
```

**Serve with hot reload:**
```bash
make dev.web       # Builds + starts Vite dev server on http://localhost:3000
```

**Frontend architecture:**
- **Reason (`.re`)** for React components — JSX works natively
- **Hash-based routing** via `Router.re` (e.g., `#/workflows`, `#/workflows/wf_1`)
- **Melange** compiles to ES modules in `_build/default/packages/octopus-web/output/`
- **Vite** serves the `index.html` and handles module resolution

**Adding a new page:**
1. Create `packages/octopus-web/YourPage.re`
2. Add the route to `Router.re`
3. Wire it up in `App.re`'s route switch

### Understanding the project layout

```
octopus/
├── dune-project          # Root configuration: packages, dependencies
├── dune-workspace        # Build contexts (default is usually enough)
├── Makefile              # All dev commands
├── SETUP.md              # This file
├── .ocamlformat          # Code formatting rules
│
├── packages/
│   ├── octopus-core/     # Shared types & protocols
│   ├── octopus-server/   # Dream HTTP/WebSocket hub
│   ├── octopus-gui/      # Desktop GUI client
│   ├── octopus-web/      # Melange + React web frontend
│   │   ├── App.re        # Root React component
│   │   ├── Router.re     # Hash-based URL router
│   │   ├── Layout.re     # Page shell with sidebar nav
│   │   ├── components/   # Reusable UI components
│   │   └── styles.css    # Global styles
│   └── octopus-e2e/      # Integration tests
│
├── index.html            # Vite HTML entry point (project root)
├── package.json          # npm deps (Vite, React)
├── vite.config.mjs       # Vite configuration
│
├── migrations/           # SQL schema migrations
├── scripts/              # Dev helper scripts
└── docs/                 # Documentation
```

---

## Editor Setup

### VS Code (recommended)

1. Install the **OCaml Platform** extension
2. Make sure `ocaml-lsp-server` is installed:
   ```bash
   opam install ocaml-lsp-server
   ```
3. Open the project folder. The extension auto-detects the OPAM switch.

> **Tip:** If the LSP doesn't start, run `eval $(opam env)` in your terminal, then restart VS Code from that terminal (`code .`).

### Vim / Neovim

- **coc.nvim:** `CocInstall coc-ocaml`
- **nvim-lspconfig:** Built-in support for `ocamllsp`
- **vim-lsp:** Install `prabirshrestha/vim-lsp` and configure `ocamllsp`

### Emacs

- Install `ocaml-mode` and `merlin` (or use `lsp-mode` with `ocaml-lsp-server`)

---

## Troubleshooting

### `make init` fails with "System dependencies missing"

Run `make doctor` and install whatever shows ❌.

### `dune: command not found`

Your shell doesn't know about the OPAM switch. Either:
```bash
eval $(opam env)   # Per-terminal
```
Or add to your `~/.bashrc` / `~/.zshrc`:
```bash
eval $(opam env --switch=default)  # Replace 'default' with your switch name
```

The Makefile handles this automatically, but your editor might not.

### `opam install . --deps-only` fails with C compilation errors

You are missing system C libraries. The exact package names depend on your OS:

| Error hint | Debian/Ubuntu | macOS |
|---|---|---|
| `libpq` not found | `sudo apt install libpq-dev` | `brew install postgresql` |
| `sqlite3` not found | `sudo apt install libsqlite3-dev` | `brew install sqlite3` |
| `pkg-config` not found | `sudo apt install pkg-config` | `brew install pkg-config` |

### Docker permission denied

If `docker ps` fails with permission denied, add yourself to the docker group:
```bash
sudo usermod -aG docker $USER
newgrp docker
```

### Tests fail after pulling new code

```bash
make clean    # Clean build artifacts
make init     # Rebuild from scratch
```

### `opam` is very slow / hangs

OPAM sometimes rebuilds the package index. Try:
```bash
opam update
opam upgrade
```

If it's still slow, you might be on a switch with many packages. The `fafcn` switch in this repo's example already has a full set, so installs are fast.

---

## Next Steps

- Read [`docs/introduction.md`](docs/introduction.md) for architecture overview
- Run `make help` to see all available commands
- Explore `packages/octopus-core/src/` to see the protocol definitions
- Start building: `packages/octopus-server/src/main.ml` is the natural next file to create
- Open `http://localhost:3000` in a browser (or run `make dev.web`)
