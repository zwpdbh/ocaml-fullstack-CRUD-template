# 02 — Node State Machine

## Status
🔴 Not started

## Priority
P0

## Phase
Foundation

## Dependencies
01 — Workflow Graph Data Model

## Description

Each node (role) in a workflow has a runtime state. At any moment, a role is either:
- **Vacant** — no occupant, tasks queue here
- **Human_driven** — a user possesses the role and is the sole driver
- **AI_driven** — an AI agent occupies the role; optionally a human is observing

This task implements the state machine with type-safe transitions and runtime persistence.

## Key Design Decisions

1. **Mutual exclusion.** Only one occupant at a time: human, AI, or nobody.
2. **Observer field on AI_driven.** A human can watch an AI work and take over at any time.
3. **Lifecycle state per role.** Idle → Pending → Working → Blocked → In_review.
4. **Runtime state is ephemeral.** It lives in memory (or ETS/cache), not the database. Only possession history is logged.

## Acceptance Criteria

- [ ] `Node_state.t` type as designed in `docs/type-driven-scenarios.md`
- [ ] `lifecycle` type: Idle | Pending | Working | Blocked | In_review
- [ ] Occupant type: Vacant | Human_driven | AI_driven with observer
- [ ] All state transition functions with `Result.t` error handling
- [ ] Runtime registry: map from `Node_id.t` to `Node_state.t`
- [ ] Thread-safe updates via `Lwt_mutex`
- [ ] Possession history log: who possessed which role when
- [ ] `.mli` files
- [ ] Tests for all transitions, including illegal ones

## OCaml Types (Final)

```ocaml
type lifecycle =
  | Idle
  | Pending of Task_id.t
  | Working of Task_id.t
  | Blocked of Task_id.t * string
  | In_review of Task_id.t

type t =
  | Vacant
  | Human_driven of { user : User_id.t; lifecycle : lifecycle }
  | AI_driven of {
      ai : Agent_id.t;
      observer : User_id.t option;
      lifecycle : lifecycle;
    }
```

## State Transition Functions

```ocaml
val claim_by_human : t -> user:User_id.t -> (t, string) result
val claim_by_ai : t -> ai:Agent_id.t -> (t, string) result
val release : t -> (t, string) result
val observe : t -> user:User_id.t -> (t, string) result
val takeover : t -> user:User_id.t -> (t, string) result
val task_arrives : t -> Task_id.t -> (t, string) result
val accept : t -> (t, string) result
val reject : t -> reason:string -> (t, string) result
val submit : t -> (t, string) result
val block : t -> reason:string -> (t, string) result
val unblock : t -> (t, string) result
val recall : t -> (t, string) result
```

## Implementation Notes

- The registry is an in-memory `Hashtbl` or `Map` protected by `Lwt_mutex.t`
- `claim_by_human` and `claim_by_ai` should fail fast if the role is already occupied
- `takeover` requires the user to be the current observer (if any)
- Log possession changes to the database for audit purposes

## Related Docs

- [`docs/type-driven-scenarios.md`](../docs/type-driven-scenarios.md) — Full scenario walkthroughs
- [`packages/learn-ocaml/src/node_state.mli`](../packages/learn-ocaml/src/node_state.mli) — Practice exercise
