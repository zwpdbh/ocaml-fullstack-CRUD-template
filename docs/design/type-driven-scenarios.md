# Octopus Scenarios — Type-Modelled User Journeys

Concrete scenarios showing how users interact with the Octopus system, modelled with OCaml sum types so **illegal states are unrepresentable**.

For the high-level design vision and feature comparison, see [`learn-from-best.md`](./learn-from-best.md).

---

## The State Machine

```ocaml
module User_id = Id.User
module Agent_id = Id.Agent
module Task_id = Id.Task

(** A task goes through these states while being processed by a role. *)
type lifecycle =
  | Idle
      (** No active task. The occupant may explore, plan, or chat freely. *)
  | Pending of Task_id.t
      (** A task has arrived and needs review before acceptance. *)
  | Working of Task_id.t
      (** The occupant is actively executing the task. *)
  | Blocked of Task_id.t * string
      (** Waiting for an external condition (downstream response, resource, etc.). *)
  | In_review of Task_id.t
      (** Task completed and submitted upstream. Waiting for approval. *)

(** The state of a single node (role) in the workflow graph.

    [Node_state.t] tells you three things at a glance:
    1. Who occupies the role (vacant, human, or AI)
    2. Whether a human is watching (observer field)
    3. What the occupant is doing with the current task (lifecycle) *)
type t =
  | Vacant
      (** No occupant. Tasks queue here until someone claims the role. *)
  | Human_driven of { user : User_id.t; lifecycle : lifecycle }
      (** A human possesses the role and is the sole driver. *)
  | AI_driven of {
      ai : Agent_id.t;
      observer : User_id.t option;
      lifecycle : lifecycle;
    }
      (** AI is the driver. Optionally a human is observing (can pause/takeover). *)
```

### Module Wrapper

In the codebase, these types live inside a `Node_state` module (or `Role_state`), so the full type is `Node_state.t`:

```ocaml
module Node_state = struct
  type lifecycle = ...
  type t = ...
end
```

Usage:
```ocaml
let s = Node_state.Human_driven { user = alice; lifecycle = Idle }
```

### Illegal States That Are Impossible

| Illegal state | Why it's impossible |
|---|---|
| A vacant role with a "Working" task | `Vacant` has no `lifecycle` field |
| A human observing another human | `Human_driven` has no `observer` field |
| A task in two states at once | `lifecycle` is a sum type — mutually exclusive |
| A blocked task with no reason | `Blocked` requires a `string` reason |

### State Transition API

```ocaml
(* Occupancy transitions — who is in the seat *)
val claim_by_human : t -> user:User_id.t -> (t, [> `Already_occupied ]) result
val claim_by_ai : t -> ai:Agent_id.t -> (t, [> `Already_occupied ]) result
val release : t -> (t, [> `Vacant ]) result

val observe : t -> user:User_id.t -> (t, [> `Not_ai_driven ]) result
val leave_observation : t -> user:User_id.t -> (t, [> `Not_observer ]) result
val takeover : t -> user:User_id.t -> (t, [> `Not_observing ]) result

(* Task lifecycle transitions — what the occupant does with the task *)
val task_arrives : t -> Task_id.t -> (t, [> `Vacant ]) result
val accept : t -> (t, [> `Vacant | `No_pending_task ]) result
val reject : t -> reason:string -> (t, [> `Vacant | `No_pending_task ]) result
val submit : t -> (t, [> `Vacant | `Not_working ]) result
val block : t -> reason:string -> (t, [> `Vacant | `Not_working ]) result
val unblock : t -> (t, [> `Vacant | `Not_blocked ]) result
val recall : t -> (t, [> `Vacant | `Not_in_review ]) result
```

### Where Is the User in Each State?

| State | Who drives | Who is present | What happens |
|---|---|---|---|
| `Vacant` | Nobody | Nobody | Tasks queue |
| `Human_driven(_, Idle)` | Human | Human only | User chats freely, builds context |
| `Human_driven(_, Pending _)` | Human | Human only | User **reviews** task, decides accept/reject/delegate/ask |
| `Human_driven(_, Working _)` | Human | Human + LLM copilot | User **executes** task; LLM suggests, completes, interprets |
| `Human_driven(_, Blocked _)` | Human | Human only | User **waits**, works on other tasks, or escalates |
| `Human_driven(_, In_review _)` | Human | Human only | User **waits** for upstream response, or recalls |
| `AI_driven(_, observer=None, Idle)` | AI | AI only | AI plans next steps autonomously |
| `AI_driven(_, observer=None, Working _)` | AI | AI only | AI executes autonomously, no human watching |
| `AI_driven(_, observer=Some user, Working _)` | AI | AI + Human observer | AI executes; human watches stream, can `/pause` |
| `AI_driven(_, observer=Some user, Paused _)` | Paused | AI + Human observer | Human can `/takeover` or `/resume` |

---

## Scenario 1: Alice and Bob Build a Project

### Setup

Workflow: **Mobile App Rewrite** (5 nodes)

```
Product Manager (Bob, human)
    │
    ▼
Tech Lead (Alice, human)
    │
    ├──► Backend Dev (AI)
    ├──► Frontend Dev (AI)
    └──► QA Engineer (AI)
```

### Phase 1: Initiation (Hat 2 — Project Manager view)

```
Bob: Creates workflow "Mobile App Rewrite"
Bob: Adds 5 nodes with default skills
Alice: Possesses "Tech Lead"        → State: Human_driven(user=Alice, Idle)
Bob: Possesses "Product Manager"    → State: Human_driven(user=Bob, Idle)
System: AI claims Backend Dev        → State: AI_driven(ai=BackendDev, observer=None, Idle)
System: AI claims Frontend Dev       → State: AI_driven(ai=FrontendDev, observer=None, Idle)
System: AI claims QA Engineer        → State: AI_driven(ai=QAEngineer, observer=None, Idle)
```

### Phase 2: Idle — Exploring and Planning

Alice just possessed Tech Lead. No tasks yet.

```
[Idle] Alice> /tasks
No active tasks. Queue is empty.

[Idle] Alice> /graph
Mobile App Rewrite
  Product Manager (Bob) ●
    │
    ▼
  Tech Lead (You) ●
    │
    ├──► Backend Dev (AI) ●
    ├──► Frontend Dev (AI) ●
    └──► QA Engineer (AI) ●

[Idle] Alice> Let's think about the auth approach. JWT vs sessions?

Good question. For a mobile app, JWT is generally preferred...
[LLM generates reasoning context, stored in role memory]
```

**State:** `Human_driven(user=Alice, Idle)` — user chats freely with role's LLM to build shared context.

### Phase 3: Pending — A Task Arrives

```
🔔 Task #7 arrived from Product Manager (Bob)
State transition: Human_driven(user=Alice, Idle)
              → Human_driven(user=Alice, Pending Task #7)

╔══════════════════════════════════════════════════════════════════════╗
║  Task #7: Design auth system for mobile app                          ║
╠══════════════════════════════════════════════════════════════════════╣
║  Description:                                                        ║
║    We need user authentication for the mobile app rewrite.           ║
║    Must support: email/password, OAuth (Google, Apple),              ║
║    and biometric (Face ID / Touch ID).                               ║
║                                                                      ║
║  Acceptance Criteria:                                                ║
║    [ ] JWT-based token system with refresh tokens                    ║
║    [ ] OAuth 2.0 integration for Google and Apple                    ║
║    [ ] Biometric auth bridge on iOS and Android                      ║
║    [ ] Password reset flow                                           ║
║    [ ] Rate limiting on login endpoints                              ║
║                                                                      ║
║  Deadline: 2026-05-15                                                ║
║  Priority: High                                                      ║
╚══════════════════════════════════════════════════════════════════════╝

[Pending: Task #7] Alice> accept
State transition: Human_driven(user=Alice, Pending Task #7)
              → Human_driven(user=Alice, Working Task #7)

[Working: Task #7] Alice>
```

Alice could also:
```
[Pending: Task #7] Alice> reject — scope too large, need biometric spec first
→ State: Human_driven(user=Alice, Idle)
→ Emits rejected Task #7 back to PM

[Pending: Task #7] Alice> delegate Backend Dev
→ State: Human_driven(user=Alice, Idle)
→ Routes Task #7 directly to Backend Dev (bypassing TL)

[Pending: Task #7] Alice> ask — Do we need SSO for enterprise clients?
→ State: Human_driven(user=Alice, Idle)
→ Creates clarification task → back to PM
```

### Phase 4: Working — Executing the Task

```
[Working: Task #7] Alice> Break this into subtasks

I'll break Task #7 into 3 parallel subtasks:
  Task #7.1: "Implement JWT backend with refresh tokens" → Backend Dev (AI)
  Task #7.2: "Build login/signup UI components" → Frontend Dev (AI)
  Task #7.3: "Write auth integration tests" → QA Engineer (AI)

Shall I create these and route them? (yes/no/modify)

[Working: Task #7] Alice> yes
✅ Created 3 subtasks and routed to downstream nodes.

[Working: Task #7] Alice> /github pr octopus/mobile-app/pull/42
[LLM fetches PR, generates review]

The PR looks good but missing refresh token rotation.

[Working: Task #7] Alice> Create task for Backend Dev: add refresh token rotation
✅ Created Task #7.4: "Add refresh token rotation" → Backend Dev (AI)

[Working: Task #7] Alice> /submit
State transition: Human_driven(user=Alice, Working Task #7)
              → Human_driven(user=Alice, In_review Task #7)
📤 Sent to Product Manager (Bob) for approval.
```

### Phase 5: Review → Rejected → Re-Working

```
🔔 Task #7 returned: REJECTED by Product Manager (Bob)
Reason: "Missing biometric auth bridge spec. Add iOS/Android integration notes."
State transition: Human_driven(user=Alice, In_review Task #7)
              → Human_driven(user=Alice, Pending Task #7)

[Pending: Task #7] Alice> accept
State transition: Human_driven(user=Alice, Pending Task #7)
              → Human_driven(user=Alice, Working Task #7)

[Working: Task #7] Alice> Let me add biometric notes...

[Working: Task #7] Alice> /submit
State transition: Human_driven(user=Alice, Working Task #7)
              → Human_driven(user=Alice, In_review Task #7)
```

### Phase 6: Blocked — Waiting for Downstream

```
[Working: Task #8] Alice> What's the current database schema for users?
I don't have direct access to that. Backend Dev owns the schema.

[Working: Task #8] Alice> @Backend Dev create task: document current user schema
✅ Created Task #9: "Document current user schema" → Backend Dev (AI)

[Working: Task #8] Alice> /block — waiting for Task #9
State transition: Human_driven(user=Alice, Working Task #8)
              → Human_driven(user=Alice, Blocked(Task #8, "Waiting for Task #9"))

[Blocked: Task #8] Alice> /tasks

Active:  (none)
Pending: Task #10 — "Review deployment plan" from DevOps (AI)
Blocked: Task #8 — "Refactor user service" (waiting for Task #9)

[Blocked: Task #8] Alice> /switch 10
State: Human_driven(user=Alice, Pending Task #10)

[Pending: Task #10] Alice> accept
State: Human_driven(user=Alice, Working Task #10)

[Working: Task #10] Alice>
```

---

## Scenario 2: Bob Observes AI and Takes Over

Alice logs off. Tech Lead becomes vacant, then AI claims it.

```
Alice: /release
State transition: Human_driven(user=Alice, Idle) → Vacant
System: AI auto-claims Tech Lead → AI_driven(ai=TechLeadAI, observer=None, Idle)
```

Later, Bob is curious what Backend Dev (AI) is doing. He **observes** (does not possess — yet).

```
Bob: observe "Backend Dev"
State transition: AI_driven(ai=BackendDev, observer=None, Working Task #7.1)
              → AI_driven(ai=BackendDev, observer=Some Bob, Working Task #7.1)
```

```
╔══════════════════════════════════════════════════════════════════════╗
║  🐙 Octopus — Mobile App Rewrite / Backend Dev (AI)                 ║
║  State:   AI_driven(ai=BackendDev, observer=Some Bob, Working Task #7.1) ║
║  Observer: Bob (watching)                                            ║
╠══════════════════════════════════════════════════════════════════════╣
║  Progress: Implementing refresh token rotation...                    ║
╠══════════════════════════════════════════════════════════════════════╣
║  Recent actions:                                                     ║
║    14:32  Read packages/auth/lib/tokens.ex                           ║
║    14:33  Modified packages/auth/lib/refresh.ex                      ║
║    14:35  Running tests: mix test test/auth/refresh_test.exs         ║
║    14:36  Test failed: expected 200, got 401                         ║
║    14:36  Investigating...                                           ║
╠══════════════════════════════════════════════════════════════════════╣
║  [Streaming] ▓▓▓▓▓▓▓▓░░░░░░░░ 54%                                  ║
╚══════════════════════════════════════════════════════════════════════╝

[Working: Task #7.1] Bob (observing)> /pause
State transition: AI_driven(ai=BackendDev, observer=Some Bob, Working Task #7.1)
              → AI_driven(ai=BackendDev, observer=Some Bob, Paused Task #7.1)
⏸️  AI execution paused.

[Paused: Task #7.1] Bob (observing)> /takeover
State transition: AI_driven(ai=BackendDev, observer=Some Bob, Paused Task #7.1)
              → Human_driven(user=Bob, Working Task #7.1)
✅ You have taken over Backend Dev.

[Working: Task #7.1] Bob> The test fails because the refresh token expiry is 0...
```

**Key:** Bob was in the system as an **observer** before he became the **driver**. The `observer` field made this explicit in the type.

---

## Scenario 3: Auto-Escalation

Backend Dev (AI) rejects Task #5 three times. Alice (TL) also rejects it twice.

```
Task #5: "Fix refresh token expiry"
  → Backend Dev: reject (can't reproduce)
    State: AI_driven(ai=BackendDev, observer=None, Working Task #5)
        → AI_driven(ai=BackendDev, observer=None, Idle)  [rejected]
  → Alice (TL): reject (still failing tests)
    State: Human_driven(user=Alice, Working Task #5)
        → Human_driven(user=Alice, Idle)  [rejected]
  → Backend Dev: reject (still can't reproduce)
    State: AI_driven(ai=BackendDev, observer=None, Working Task #5)
        → AI_driven(ai=BackendDev, observer=None, Idle)  [rejected]
  → Alice (TL): reject (escalating)
    State: Human_driven(user=Alice, Working Task #5)
        → Human_driven(user=Alice, Idle)  [rejected]
  → System: Auto-escalates to Product Manager (Bob)
    Task #5 re-routed to PM node
```

**Bob (as PM, Hat 1):**
```
PM CLI> review 5
[Escalated from Tech Lead — refresh token bug, 5 rejections]
PM CLI> /zoom schedule debug session with Alice and Backend Dev
PM CLI> assign 5 to Alice with note: "Please pair with Backend Dev"
```

---

## Scenario 4: Restructure from Hat 2

The project needs deployment. Alice (in Project Manager view) adds a new node.

```
Alice: Project Manager view (Hat 2)
  → "Add node: DevOps Engineer"
  → Connects: Tech Lead → DevOps
  → Assigns skill: "Docker, AWS, CI/CD"
  → Sets occupancy: AI
  → Immediately creates Task #6: "Set up staging environment" → DevOps
```

This is an **administrative action**, not a task protocol message. It happens outside the agent graph via the Project Manager dashboard.

---

## Commands Reference

| Command | Valid state(s) | Effect |
|---|---|---|
| `/tasks` | Any occupied | Show full task queue |
| `/graph` | Any occupied | Show workflow graph |
| `/accept [id]` | `Pending _` | Accept → `Working` |
| `/reject [id] — reason` | `Pending _` | Reject → `Idle` |
| `/delegate [role]` | `Pending _` | Forward → `Idle` |
| `/ask — question` | `Pending _` | Clarification → `Idle` |
| `/submit` | `Working _` | Submit → `In_review` |
| `/block — reason` | `Working _` | Pause → `Blocked` |
| `/unblock` | `Blocked _` | Resume → `Working` |
| `/recall [id]` | `In_review _` | Pull back → `Working` |
| `/escalate [id]` | Any occupied | Send to upstream |
| `/switch [id]` | Any occupied | Change active task |
| `/pause` | `Working _` (AI driver) | Pause AI execution |
| `/resume` | Paused | Resume AI execution |
| `/takeover` | Paused / observing | Human becomes driver |
| `/release` | Any occupied | Become `Vacant` |

---

## Design Principles

1. **Freeform inside, structured between.** A role's internal state is messy. What crosses to another role is a clean task.

2. **Humans and AI are interchangeable.** Any role can be `Human_driven` or `AI_driven`. The task protocol doesn't care.

3. **The org chart is alive.** Roles and edges change. The workflow evolves.

4. **Tasks are the API between roles.** No chat across boundaries. Automatic audit trail.

5. **Escalation is automatic.** Rejected/blocked tasks bubble up until resolved.
