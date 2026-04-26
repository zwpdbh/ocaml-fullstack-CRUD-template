# 11 — Human-in-the-Loop Approval

## Status
🔴 Not started

## Priority
P2

## Phase
Autonomy

## Dependencies
02 — Node State Machine, 03 — Task Protocol

## Description

When an AI agent is uncertain, attempts a high-risk action, or fails repeatedly, it should pause and ask for human approval. This is the safety mechanism that prevents AI from running autonomously in dangerous situations.

## Key Design Decisions

1. **Approval is a task subtype.** `Approval_request.t` extends `Task.t` with: requested_action, risk_level, timeout.
2. **Humans can approve, reject, or modify.** The AI receives the decision and continues or aborts.
3. **Timeout defaults to escalation.** If no human responds within N minutes, the request escalates.
4. **Risk levels are configurable per workflow.** Some workflows require approval for all external API calls; others are more permissive.

## Acceptance Criteria

- [ ] `Approval_request.t` type with risk level and timeout
- [ ] AI can create an approval request task routed to its parent role
- [ ] Human receives the request in their CLI and Project Manager view
- [ ] Approve → AI continues
- [ ] Reject → AI aborts or retries with modifications
- [ ] Modify → Human edits the action, AI receives the updated plan
- [ ] Timeout → auto-escalate to next upstream role
- [ ] `.mli` files
- [ ] Tests for approve, reject, modify, timeout

## OCaml Types (Draft)

```ocaml
type risk_level = Low | Medium | High | Critical

type approval_request = {
  task : Task.t;
  requested_action : string;
  risk_level : risk_level;
  timeout_minutes : int;
  decision : decision option;
}

and decision =
  | Approved
  | Rejected of string
  | Modified of string
```

## Implementation Notes

- Build on top of the existing Task Protocol (Task 03)
- Use the Task Routing Engine (Task 04) to route approval requests upstream
- Consider a background Lwt thread that checks for timed-out approvals every minute

## Related Docs

- [`docs/learn-from-best.md`](../docs/learn-from-best.md) — Human approval in Phase 3 roadmap
