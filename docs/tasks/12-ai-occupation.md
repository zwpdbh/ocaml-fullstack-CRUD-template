# 12 — AI Role Occupation

## Status
🔴 Not started

## Priority
P2

## Phase
Autonomy

## Dependencies
02 — Node State Machine, 05 — Role Memory, 11 — Human Approval

## Description

An AI agent can occupy a vacant role, receive tasks, reason about them, execute autonomously, and report back. When stuck, it asks for help. A human can observe its work in real-time and take over at any moment.

## Key Design Decisions

1. **AI uses the same task protocol as humans.** The task lifecycle is identical.
2. **AI reads role memory before starting.** It knows the context and previous decisions.
3. **AI can invoke tools.** Same tools available to human role players: GitHub, Jira, shell, etc.
4. **AI execution is streaming.** Humans can watch the reasoning trail in real-time.

## Acceptance Criteria

- [ ] AI agent type with: model, system prompt, tool list, max iterations
- [ ] AI claims a vacant role via `claim_by_ai`
- [ ] AI reads role memory on claim
- [ ] AI receives a task, reasons about it, executes, submits result
- [ ] AI can pause itself and create an approval request (Task 11)
- [ ] Human can observe AI execution via `observer` field
- [ ] Human can `/pause` and `/takeover` from AI
- [ ] AI releases role on completion or when human takes over
- [ ] `.mli` files
- [ ] Tests for claim, execute, submit, pause, takeover

## OCaml Types (Draft)

```ocaml
type agent = {
  id : Agent_id.t;
  model : string;
  system_prompt : string;
  tools : string list;
  max_iterations : int;
}

val run_agent :
  agent:agent ->
  workflow_id:Workflow_id.t ->
  node_id:Node_id.t ->
  task:Task.t ->
  (Task.t, string) result Lwt.t
```

## Implementation Notes

- Start with a stub LLM integration (hardcoded responses or echo)
- Real LLM integration (OpenAI, Anthropic, local) is a later task
- The agent loop: receive task → read memory → plan → execute tools → self-evaluate → submit or request approval
- Streaming output can be implemented later; start with batch execution

## Related Docs

- [`docs/type-driven-scenarios.md`](../docs/type-driven-scenarios.md) — Scenario 2 (Bob observes AI and takes over)
- [`packages/learn-ocaml/src/telemetry_buffer.mli`](../packages/learn-ocaml/src/telemetry_buffer.mli) — Lwt exercise
