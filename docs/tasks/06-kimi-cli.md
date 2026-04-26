# 06 — Kimi CLI Interface

## Status
🔴 Not started

## Priority
P1

## Phase
Foundation

## Dependencies
02 — Node State Machine, 03 — Task Protocol

## Description

When a user possesses a role, they see a Kimi CLI-like interface. This is **Layer 1** of the interaction model: freeform input, `/commands`, tool invocation. But what the user types is parsed into structured tasks that flow to other roles (Layer 2).

The CLI is the user's window into their role. It shows:
- Current role name and state
- Active task (if any)
- Task queue
- Freeform prompt for input

## Key Design Decisions

1. **The prompt always shows the active task.** `[Working: Task #7] Alice>` grounds every message in context.
2. **Freeform input is parsed by an LLM.** The LLM decides if the user is exploring, acting, delegating, or completing.
3. **`/commands` bypass the LLM.** They are parsed directly for speed and reliability.
4. **Output from tools and task creation is shown inline.** Like Kimi CLI, the user sees streaming progress.

## Acceptance Criteria

- [ ] CLI session type that tracks: user, role, node_state, active_task
- [ ] Parse `/commands`: `/accept`, `/reject`, `/submit`, `/block`, `/tasks`, `/graph`, `/release`
- [ ] Parse freeform input via LLM prompt (stub LLM call with hardcoded responses for now)
- [ ] Freeform → structured task creation (e.g., "@Backend Dev implement auth" → creates Task)
- [ ] Display role state in prompt header
- [ ] Display task queue on `/tasks`
- [ ] Display workflow graph on `/graph`
- [ ] `.mli` files
- [ ] Tests for command parsing and task extraction

## OCaml Types (Draft)

```ocaml
type session = {
  user : User_id.t;
  workflow_id : Workflow_id.t;
  node_id : Node_id.t;
  state : Node_state.t;
}

val handle_input : session -> string -> (session, string) result Lwt.t
val handle_command : session -> Command_parser.t -> (session, string) result Lwt.t
```

## Implementation Notes

- Start with the command parser from `packages/learn-ocaml/src/command_parser.mli`
- For LLM parsing of freeform input, use a simple system prompt template
- The CLI can be a Dream handler (HTTP) or a terminal app (later). For now, build the core logic.

## Related Docs

- [`docs/type-driven-scenarios.md`](../docs/type-driven-scenarios.md) — Full CLI scenario walkthrough
- [`packages/learn-ocaml/src/command_parser.mli`](../packages/learn-ocaml/src/command_parser.mli) — Command parsing exercise
