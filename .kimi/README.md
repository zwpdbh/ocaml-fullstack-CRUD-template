# Kimi Configuration for Octopus

This folder contains Kimi configuration for the Octopus OCaml project.

## MCP Server

The `mcp.json` configures the Octopus MCP server for runtime introspection:

```bash
# Start the Dream server first (with MCP enabled)
ENABLE_MCP=1 make dev

# Then run Kimi with MCP
kimi --mcp-config-file .kimi/mcp.json
```

## Octopus Skill

The `skills/octopus/` folder contains a Kimi skill that provides:

- Project context (architecture, components)
- Development workflows (TDD, code quality)
- Essential commands (testing, formatting)
- Patterns and best practices
- Troubleshooting guides

### Skill Contents

```
skills/octopus/
├── SKILL.md              # Main skill instructions
└── references/
    ├── AGENTS.md         # Agent coding guidelines & conventions
    ├── SETUP.md          # Setup & installation guide
    └── INTRODUCTION.md   # Project introduction
```

### Using the Skill

The skill automatically triggers when you:
- Edit files in `packages/*/`
- Run `make` commands
- Work with `dune` files
- Ask about Octopus-specific patterns

### Loading References

The skill loads `SKILL.md` automatically. References are loaded on-demand:

- **AGENTS.md** - Load for: coding conventions, error handling, Lwt patterns
- **SETUP.md** - Load for: installation, development setup
- **INTRODUCTION.md** - Load for: project overview, architecture

## Usage Examples

```bash
# Start Kimi with MCP (from project root)
cd /home/zw/code/ocaml_programming/octopus
kimi --mcp-config-file .kimi/mcp.json

# Inside Kimi, the skill provides context for queries like:
# - "How do I add a new MCP tool?"
# - "What's the TDD workflow?"
# - "Run the quality checks"
# - "Explain the telemetry system"
```
