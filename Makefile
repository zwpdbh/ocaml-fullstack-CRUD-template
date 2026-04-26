# Octopus OCaml Development Makefile
# Unified build, test, and quality checks for all packages
#
# This Makefile automatically detects whether 'dune' is in PATH (i.e. whether
# 'eval $(opam env)' has been run). If not, it falls back to 'opam exec -- dune'
# so commands work from a fresh shell.

# Bootstrap: if dune is not in PATH (opam env not loaded), use 'opam exec --'.
DUNE := $(shell command -v dune 2>/dev/null || echo "opam exec -- dune")
OPAM := $(shell command -v opam 2>/dev/null || echo "opam")

.PHONY: help doctor setup init install build build.gui build.web \
        db.up db.down db.reset db.migrate db.seed \
        migrate migrate.status migrate.new migrate.rollback migrate.down \
        seed \
        server dev dev.web dev.cli serve.web server.gui kill kill.web kill.cli kill.gui \
        watch test test.all test.fast test.learn test.core test.server test.gui test.e2e test.e2e.full test.e2e.protocol test.watch \
        format format.check precommit \
        check check.fast lint warnings \
        clean reset docs routes logs kimi

# Default target shows help
help:
	@echo "Octopus OCaml - Development Commands"
	@echo "===================================="
	@echo ""
	@echo "Setup & Installation:"
	@echo "  make doctor         - Check your system is ready"
	@echo "  make setup          - Quick setup (deps, compile)"
	@echo "  make init           - Full initial setup (checks, deps, db, compile)"
	@echo "  make install        - Install OPAM dependencies for all packages"
	@echo ""
	@echo "Database (Local - for octopus-server):"
	@echo "  make db.up          - Start PostgreSQL database (Docker)"
	@echo "  make db.down        - Stop PostgreSQL database"
	@echo "  make db.reset       - Reset database (drop, create, migrate, seed)"
	@echo "  make db.migrate     - Run database migrations"
	@echo "  make db.seed        - Seed the database"
	@echo ""
	@echo "Migration Workflow:"
	@echo "  make migrate                          - Run pending migrations (alias: db.migrate)"
	@echo "  make migrate.status                   - Show applied/pending migrations"
	@echo "  make migrate.new MIGRATION_NAME=x     - Create a new migration file pair"
	@echo "  make migrate.rollback                 - Rollback last migration"
	@echo "  make migrate.down MIGRATION_COUNT=2   - Rollback N migrations"
	@echo "  make seed                             - Run seed files (alias: db.seed)"
	@echo ""
	@echo "Development Servers:"
	@echo "  make dev            - Start Dream backend server (port 8000)"
	@echo "  make dev.web        - Start Vite frontend dev server (port 3000)"
	@echo "  make dev.cli        - Start GUI client"
	@echo "  make kill           - Kill backend server on port 8000"
	@echo "  make kill.web       - Kill frontend dev server on port 3000"
	@echo "  make kill.cli       - Kill GUI client"
	@echo ""
	@echo "MCP (Model Context Protocol):"
	@echo "  ENABLE_MCP=1 make dev   - Start server with MCP endpoint (/mcp)"
	@echo ""
	@echo "Testing:"
	@echo "  make test           - Run all tests (~fast)"
	@echo "  make test.all       - ALL tests (same as 'make test' for now)"
	@echo "  make test.fast      - Fast tests only"
	@echo "  make test.core      - Run octopus-core tests"
	@echo "  make test.server    - Run octopus-server tests"
	@echo "  make test.gui       - Run octopus-gui tests"
	@echo "  make test.e2e       - Show E2E test options"
	@echo "  make test.e2e.protocol - Run protocol tests only"
	@echo "  make test.e2e.full  - Run full E2E tests (requires running server)"
	@echo "  make watch          - Run dune build in watch mode (keeps LSP alive)"
	@echo "  make test.watch     - Run tests in watch mode"
	@echo ""
	@echo "Code Quality (Essential):"
	@echo "  make format         - Format all OCaml code"
	@echo "  make format.check   - Check formatting without modifying"
	@echo "  make precommit      - Full precommit (format + warnings + tests)"
	@echo "  make check          - Full quality check (format + warnings + build)"
	@echo "  make check.fast     - Quick quality check (format + build)"
	@echo "  make lint           - Same as check"
	@echo ""
	@echo "Static Analysis:"
	@echo "  make warnings       - Check for compiler warnings"
	@echo ""
	@echo "Build & Release:"
	@echo "  make build          - Build all packages"
	@echo "  make build.gui      - Build GUI binary"
	@echo "  make clean          - Clean build artifacts"
	@echo "  make reset          - Full reset (clean + setup)"
	@echo ""
	@echo "Utilities:"
	@echo "  make docs           - Generate documentation"
	@echo "  make routes         - List all routes (once server is implemented)"
	@echo "  make logs           - Fetch recent server events (requires running server)"
	@echo "  make kill           - Kill the backend server (port 8000)"
	@echo "  make kill.cli       - Kill the GUI client"
	@echo "  make kimi           - Start Kimi CLI with MCP and skills"

# =============================================================================
# Diagnostics
# =============================================================================

doctor:
	@bash scripts/check-sysdeps.sh

# =============================================================================
# Setup & Installation
# =============================================================================

setup:
	@echo "📦 Setting up Octopus OCaml..."
	@$(OPAM) install . --deps-only --yes
	@$(DUNE) build
	@echo "✅ Setup complete!"

init:
	@echo ""
	@echo "🚀 Initializing Octopus OCaml from fresh clone..."
	@echo "==================================================="
	@echo ""
	@echo "🔍 Step 1/4: Checking system dependencies..."
	@bash scripts/check-sysdeps.sh || { echo ""; echo "💥 Please fix the errors above and run 'make init' again."; exit 1; }
	@echo ""
	@echo "📦 Step 2/4: Installing OPAM dependencies..."
	@echo "   (This may take a few minutes on first run...)"
	@$(OPAM) install . --deps-only --yes
	@echo ""
	@echo "🔧 Step 3/4: Building..."
	@$(DUNE) build
	@echo ""
	@echo "🗄️  Step 4/4: Setting up database..."
	@$(MAKE) db.up
	@$(MAKE) db.migrate
	@echo ""
	@echo "================================================"
	@echo "✅ Project initialized successfully!"
	@echo ""
	@echo "Next steps:"
	@echo "  1. Run 'make server' to start the Dream server"
	@echo "  2. Run 'make test' to verify everything works"
	@echo "  3. Run 'make dev' to start developing"
	@echo ""

install:
	@$(OPAM) install . --deps-only --yes
	@echo "✅ Dependencies installed"

build:
	@bash -c 'eval $$(opam env) && dune build'
	@echo "✅ All packages built"

build.gui:
	@echo "🔨 Building GUI binary..."
	@$(DUNE) build octopus-gui
	@echo "✅ GUI binary built"

build.web:
	@echo "🔨 Building Melange web frontend..."
	@$(DUNE) build @melange
	@echo "✅ Web frontend built in _build/default/packages/octopus-web/output/"

dev.web: build.web
	@echo "🚀 Starting Vite dev server on port 3000..."
	@PORT_PID=$$(lsof -ti :3000 2>/dev/null); \
	if [ -n "$$PORT_PID" ]; then \
		echo "🔍 Port 3000 is occupied by PID $$PORT_PID, killing it..."; \
		kill -9 $$PORT_PID 2>/dev/null || true; \
		sleep 0.5; \
	fi
	@npx vite serve --port 3000 --open

# Backward compatibility alias
serve.web: dev.web

# =============================================================================
# Database (for octopus-server)
# =============================================================================

# Match the database name created by db.up
export DATABASE_URL := postgresql://postgres:postgres@localhost:5433/octopus_ocaml_dev

db.up:
	@echo "🔍 Checking if PostgreSQL is running on port 5433..."
	@if docker ps --format '{{.Names}}' | grep -q '^octopus-ocaml-db$$'; then \
		echo "✅ PostgreSQL container 'octopus-ocaml-db' is already running"; \
	else \
		echo "Starting PostgreSQL container..."; \
		docker run -d --name octopus-ocaml-db \
			-p 5433:5432 \
			-e POSTGRES_USER=postgres \
			-e POSTGRES_PASSWORD=postgres \
			-e POSTGRES_DB=octopus_ocaml_dev \
			-v octopus_ocaml_pgdata:/var/lib/postgresql/data \
			postgres:15-alpine >/dev/null 2>&1; \
		echo "⏳ Waiting for database to be ready..."; \
		sleep 2; \
		until docker exec octopus-ocaml-db pg_isready -U postgres >/dev/null 2>&1; do \
			echo "  PostgreSQL is starting..."; \
			sleep 1; \
		done; \
		echo "✅ PostgreSQL is ready on localhost:5433"; \
	fi

db.down:
	@echo "Stopping PostgreSQL container..."
	@docker stop octopus-ocaml-db >/dev/null 2>&1 && docker rm octopus-ocaml-db >/dev/null 2>&1
	@echo "✅ PostgreSQL container stopped"

db.reset: db.down db.up db.migrate db.seed
	@echo "✅ Database reset complete"

db.migrate:
	@echo "🗄️  Running database migrations..."
	@$(DUNE) exec octopus-migrate -- up

db.seed:
	@echo "🌱 Seeding database..."
	@$(DUNE) exec octopus-migrate -- seed

# =============================================================================
# Migration Convenience Targets
# =============================================================================

migrate: db.migrate

migrate.status:
	@echo "🗄️  Migration status..."
	@$(DUNE) exec octopus-migrate -- status

migrate.new:
	@if [ -z "$(MIGRATION_NAME)" ]; then \
		echo "❌ Usage: make migrate.new MIGRATION_NAME=create_users_table"; \
		exit 1; \
	fi
	@echo "📝 Creating migration $(MIGRATION_NAME)..."
	@$(DUNE) exec octopus-migrate -- new $(MIGRATION_NAME)

migrate.rollback:
	@echo "🗄️  Rolling back last migration..."
	@$(DUNE) exec octopus-migrate -- down --count 1

migrate.down:
	@if [ -z "$(MIGRATION_COUNT)" ]; then \
		echo "❌ Usage: make migrate.down MIGRATION_COUNT=2"; \
		exit 1; \
	fi
	@echo "🗄️  Rolling back $(MIGRATION_COUNT) migration(s)..."
	@$(DUNE) exec octopus-migrate -- down --count $(MIGRATION_COUNT)

seed: db.seed

# =============================================================================
# Development Servers
# =============================================================================

server: db.up db.migrate
	@echo "🚀 Starting Dream server..."
	@$(DUNE) exec octopus-server
	# TODO: once packages/octopus-server/src/main.ml exists

dev: server

dev.cli:
	@echo "🚀 Starting Octopus GUI..."
	@$(DUNE) exec octopus-gui
	# TODO: once packages/octopus-gui/src/main.ml exists

# Backward compatibility alias
server.gui: dev.cli

# Kill the main server process (port 8000)
kill:
	@echo "🔍 Checking for server processes on port 8000..."
	@PIDS=$$(lsof -ti :8000 2>/dev/null); \
	if [ -n "$$PIDS" ]; then \
		echo "💀 Killing server processes: $$PIDS"; \
		kill -9 $$PIDS 2>/dev/null; \
		echo "✅ Server on port 8000 stopped"; \
	else \
		echo "✅ No server running on port 8000"; \
	fi

# Kill the GUI / CLI process
kill.cli:
	@echo "🔍 Checking for GUI processes..."
	@PIDS=$$(pgrep -f "octopus-gui" 2>/dev/null); \
	if [ -n "$$PIDS" ]; then \
		echo "💀 Killing GUI processes: $$PIDS"; \
		kill -9 $$PIDS 2>/dev/null; \
		echo "✅ GUI stopped"; \
	else \
		echo "✅ No GUI running"; \
	fi

# Backward compatibility alias
kill.gui: kill.cli

# Kill whatever is using port 3000 (Vite dev server)
kill.web:
	@echo "🔍 Checking for processes on port 3000..."
	@PIDS=$$(lsof -ti :3000 2>/dev/null); \
	if [ -n "$$PIDS" ]; then \
		echo "💀 Killing processes on port 3000: $$PIDS"; \
		kill -9 $$PIDS 2>/dev/null; \
		echo "✅ Port 3000 freed"; \
	else \
		echo "✅ Nothing running on port 3000"; \
	fi

# =============================================================================
# Testing
# =============================================================================

test: test.fast
	@echo "✅ Project tests passed"

test.all: test.fast test.learn
	@echo "✅ All tests passed"

test.fast:
	@echo "🧪 Running project tests..."
	@$(DUNE) test packages/octopus-core packages/octopus-server packages/dream-mcp packages/octopus-dev

test.learn:
	@echo "🧪 Running learn-ocaml tests..."
	@$(DUNE) test packages/learn-ocaml

test.core:
	@echo "🧪 Running octopus-core tests..."
	@$(DUNE) build packages/octopus-core/test/test_protocol.exe
	@$(DUNE) exec packages/octopus-core/test/test_protocol.exe

test.server:
	@echo "🧪 Running octopus-server tests..."
	@$(DUNE) test packages/octopus-server

test.gui:
	@echo "🧪 Running octopus-gui tests..."
	@$(DUNE) test packages/octopus-gui

# =============================================================================
# E2E Testing
# =============================================================================

test.e2e:
	@echo "🧪 E2E Test Options"
	@echo "==================="
	@echo ""
	@echo "E2E tests verify the integration between octopus-server and GUI."
	@echo ""
	@echo "Available commands:"
	@echo ""
	@echo "  make test.e2e.protocol  - Run protocol tests (fast, no server needed)"
	@echo "                           Tests message serialization and protocol validation"
	@echo ""
	@echo "  make test.e2e.full      - Run full E2E tests (requires running server)"
	@echo "                           Tests complete workflow:"
	@echo "                           • Create workflow and node"
	@echo "                           • Generate connection string"
	@echo "                           • Connect GUI to server"
	@echo "                           • Send messages end-to-end"
	@echo ""
	@echo "Prerequisites for full E2E tests:"
	@echo "  1. PostgreSQL database running: make db.up"
	@echo "  2. Dream server running: make server (in another terminal)"
	@echo ""

test.e2e.protocol: test.core
	@echo "✅ Protocol tests passed"

test.e2e.full:
	@echo "🧪 Running full E2E tests..."
	@echo ""
	@echo "⚠️  Prerequisites check:"
	@echo "   - Server:     \c"
	@if curl -s http://localhost:8000/health >/dev/null 2>&1; then echo "✅ Running"; else echo "❌ Not running (run: make server in another terminal)"; exit 1; fi
	@echo ""
	@$(DUNE) test packages/octopus-e2e

watch:
	@echo "👀 Running dune in watch mode (keeps LSP/RPC alive)..."
	@bash -c 'eval $$(opam env) && dune build -w'

test.watch:
	@echo "👀 Running tests in watch mode..."
	@$(DUNE) build -w @runtest

# =============================================================================
# Code Quality (The Essentials)
# =============================================================================

format:
	@$(DUNE) build @fmt --auto-promote
	@echo "✅ Code formatted"

format.check:
	@$(DUNE) build @fmt
	@echo "✅ Formatting OK"

# Path to the built octopus-dev binary (avoids 'dune exec' overhead)
OCTOPUS_DEV := _build/default/packages/octopus-dev/bin/main.exe

$(OCTOPUS_DEV): packages/octopus-dev/**/*.ml packages/octopus-dev/**/*.mli
	@$(DUNE) build packages/octopus-dev

# Full quality check (project packages only - default for daily use)
check: $(OCTOPUS_DEV)
	@$(OCTOPUS_DEV) check-project

# Check the learn-ocaml peer-programming package
check.learn: $(OCTOPUS_DEV)
	@$(OCTOPUS_DEV) check-learn

# Check all packages (project + learn)
check.all: $(OCTOPUS_DEV)
	@$(OCTOPUS_DEV) check-all

# Quick quality check (fast - for frequent use)
check.fast: $(OCTOPUS_DEV)
	@$(OCTOPUS_DEV) check-build

lint: check.all

precommit: check.all
	@echo "✅ Precommit checks passed"

# =============================================================================
# Static Analysis
# =============================================================================

# OCaml's type system is already sound — no Dialyzer equivalent needed.
# We treat compiler warnings as the static analysis baseline.

warnings:
	@echo "🔍 Checking for compiler warnings..."
	@$(DUNE) build
	@echo "✅ No compiler warnings"

# =============================================================================
# Build & Release
# =============================================================================

clean:
	@$(DUNE) clean
	@rm -rf _opam/
	@echo "✅ Build artifacts cleaned"

reset: clean setup

docs:
	@$(DUNE) build @doc
	@echo "✅ Documentation built in _build/default/_doc/_html/"

routes:
	@echo "📍 Routes will be listed here once the server is implemented"
	@echo "   (Dream router introspection or generated OpenAPI spec)"

logs:
	@echo "📋 Recent server events:"
	@curl -s http://localhost:8000/debug/events 2>/dev/null | python3 -m json.tool 2>/dev/null || curl -s http://localhost:8000/debug/events 2>/dev/null || echo "❌ Server not running on localhost:8000"

# =============================================================================
# Kimi CLI
# =============================================================================

kimi:
	@echo "🤖 Starting Kimi CLI with MCP and skills..."
	@kimi --mcp-config-file .kimi/mcp.json --skills-dir .kimi/skills/octopus
