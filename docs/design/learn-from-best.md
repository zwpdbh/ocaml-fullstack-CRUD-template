# Learn from the Best

A user-centric feature analysis of reference agent applications, refined through the lens of **Octopus's core concept**:

> A workflow is a project's org chart. Humans and AI occupy roles (nodes) — **one at a time**. Users interact free-form like Kimi CLI when possessing a role. But what flows between roles is **structured tasks**, not chat messages.

This is the single biggest departure from the Elixir prototype (`octopus_umbrella`), where arbitrary messages flowed between nodes via `@broadcast` and `@nodename`.

---

## Reference Projects

| Project | Location | User Model |
|---|---|---|
| **Multica** | `tmp/multica-elixir-to-learn` | Project tracker where agents are assignees |
| **Wiseflow** | `tmp/elixir-to-learn-wiseflow` | CEO hires AI crews via chat |
| **AlexClaw** | `tmp/elixir-AlexClaw` | General-purpose agent OS with automation workflows |
| **Octopus (Elixir)** | `octopus_umbrella` | Visual graph where arbitrary chat flows between nodes |

**None of these match our model exactly.** We are building something new.

---

## Octopus's Core Concept: Role-Based Project Organization

### The Analogy

Imagine a software company:
- There is an **org chart** (who reports to whom, who collaborates with whom)
- People have **roles**: Product Manager, Tech Lead, Backend Dev, QA, Designer
- You talk to your colleagues in Slack (freeform)
- But **actual work** flows as Jira tickets: structured, tracked, reviewable
- A PM writes a ticket → assigns to Tech Lead → TL breaks into subtasks → assigns to devs → devs submit for QA → QA approves or rejects

**Octopus is that company, but roles can be played by humans OR AI agents — one at a time per role.**

### Possession = Mutual Exclusion

**A node (role) has exactly one occupant at any moment:** either a human user or an AI agent. Not both. Not none (if the role is vacant, tasks queue until someone claims it).

```
Node: "Tech Lead"
  ├─ 09:00 Alice possesses → human drives
  ├─ 12:00 Alice releases → vacant (tasks queue)
  ├─ 13:00 AI auto-claims → autonomous execution
  ├─ 15:00 Bob possesses → human takes over from AI
  └─ 18:00 Bob releases → AI resumes
```

This is what "possession" means: **exclusive control**. When you possess a role, you are that role. When AI possesses it, the AI is that role. The runtime records who was in control when each task was completed.

---

## Role State Machine

We model the role state as OCaml sum types so **illegal states are unrepresentable**. The full type definitions, state transitions, and concrete scenario walkthroughs live in [`type-driven-scenarios.md`](./type-driven-scenarios.md).

### Core Types (Summary)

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

- `Vacant` — no occupant, tasks queue
- `Human_driven` — human is the sole driver, LLM is copilot
- `AI_driven` — AI is the driver; optional `observer` lets a human watch and interrupt

See [`type-driven-scenarios.md`](./type-driven-scenarios.md) for the full type API, illegal states table, and four annotated scenarios:
1. Alice and Bob build a project together
2. Bob observes AI execution and takes over
3. Auto-escalation after repeated rejections
4. Workflow restructure from Project Manager view

---

## The Two Hats

Every user wears **two hats**. These are separate interfaces, separate mental models, and separate permissions.

### Hat 1: Role Player (Inside the Graph)

> You are not "talking to an agent." You **are** the agent — exclusively.

When you possess a role (node), you inhabit it. Your CLI is that role's interface. Everything you type becomes that role's context, memory, and output. The CLI shows the state explicitly:

```
╔══════════════════════════════════════════════════════════════════════╗
║  🐙 Octopus — Mobile App Rewrite / Tech Lead (Alice)                ║
╠══════════════════════════════════════════════════════════════════════╣
║  State:   Human_driven(user=Alice, Working Task #7)                  ║
╠══════════════════════════════════════════════════════════════════════╣
║  Task #7: Design auth system for mobile app                          ║
║  From:    Product Manager (Bob)                                     ║
╚══════════════════════════════════════════════════════════════════════╝

[Working: Task #7] Alice>
```

**Key properties:**
- Only one occupant at a time: you, or AI, or nobody (vacant)
- You see only what your role sees: your tasks, your memory, your tools
- You communicate with other roles **exclusively through tasks**
- You can release possession → the role becomes vacant or AI claims it

### Hat 2: Project Manager (Above the Graph)

> You are not a node. You are the architect and supervisor.

A separate web dashboard shows the entire workflow: all agents, all tasks, all queues, all history. This is where you monitor, intervene, and restructure.

**Key properties:**
- You see everything: cross-role, cross-task, cross-history
- You can act on any task or any agent
- You can rewire the graph (add/remove nodes, change edges)
- You can possess any role from here (switch to Hat 1)
- Your actions are logged as "administrative overrides"

### Is There a "System Role"?

**No.** There is no "System" node in the graph. The graph is pure: only agent roles, only tasks between them.

**But there is a runtime above the graph.** The runtime is not a role. It is invisible infrastructure:

| Concern | Who handles it | How |
|---|---|---|
| Task routing along edges | **Runtime** | Reads graph topology, delivers tasks |
| Vacant role queue | **Runtime** | Tasks pile up, visible in Project Manager view |
| Timeout / stale task | **Runtime** | Marks blocked, notifies relevant users |
| Auto-escalation after N rejections | **Runtime** | Routes up the graph, then to Project Manager view |
| Graph restructure | **User in Hat 2** | Administrative action, not a task |
| Emergency stop / pause | **User in Hat 2** | Administrative action |
| Notification delivery | **Runtime** | Inbox, email, webhook |

**Agents never talk to "the system."** They only talk to other agents via tasks. The runtime is invisible to them.

---

## Feature Comparison: What Does Each App Let Users Do?

### Multica — "Jira where some teammates are AI"

**What a user can do:**
- Create issues with status, priority, due date, assignee (human or agent)
- Drag-and-drop Kanban board
- Comment on issues with threaded discussions
- Create sub-issues with parent progress tracking
- Create projects with leads and status
- Configure AI agents with instructions, skills, runtime
- Create reusable skills and import from marketplaces
- Connect compute runtimes (local daemon or cloud)
- Inbox for mentions and updates
- Chat directly with any agent in a floating window
- Cancel running agent tasks mid-stream

**What's relevant to Octopus:**
- ✅ Treating agents as team members (same assignee dropdown)
- ✅ Kanban board for tracking work
- ✅ Inbox / notifications
- ❌ Issues are passive tickets, not structured tasks flowing through an org chart
- ❌ No concept of "possession" — you don't act *as* the agent, you chat *at* it

---

### Wiseflow — "CEO managing AI departments via chat"

**What a user can do:**
- Talk to a Main Agent that dispatches to specialist crews
- Recruit crews from templates (Content, Sales, IT, Design)
- Inject business context per crew
- Route tasks via `@crew_name` in chat
- Let crews self-heal by auto-spawning IT support

**What's relevant to Octopus:**
- ✅ Crew specialization (narrow roles)
- ✅ Business context per role
- ✅ `@mention` routing feels natural
- ❌ No structured task flow — everything is chat
- ❌ No visual org chart or project structure
- ❌ No human-in-the-loop as role player

---

### AlexClaw — "Agent Operating System"

**What a user can do:**
- Chat with persistent-memory agent
- Enable Reasoning Mode: agent plans, executes, self-evaluates, iterates
- **Intervene in real-time**: pause, resume, steer, abort reasoning
- Build multi-step workflows with branching and cron scheduling
- Export/import workflows as JSON
- 20+ built-in skills + hot-load custom skills
- Telegram/Discord bot interfaces
- 2FA for sensitive operations
- Multi-node clustering
- MCP server for external clients

**What's relevant to Octopus:**
- ✅ Reasoning loop with user intervention
- ✅ Pause/resume/abort during execution
- ✅ Skills system
- ❌ Workflows are automation pipelines, not project org charts
- ❌ No concept of multiple humans collaborating in one workflow
- ❌ No task flow between roles

---

### Octopus (Elixir Prototype) — "Visual graph where chat flows everywhere"

**What a user can do:**
- Design workflows on a React Flow canvas
- Add nodes, connect edges, assign skills
- Generate connection strings for CLI agents
- Chat per node with `@broadcast` and `@nodename`
- Threaded replies in chat
- Kanban board per workflow

**What we learned:**
- ✅ Visual workflow designer is powerful
- ✅ Connection tokens bridge web and CLI
- ✅ Threaded chat reduces noise
- ❌ **Arbitrary messages flowing between nodes is wrong** — this is the key lesson
- ❌ No structured task protocol
- ❌ Humans don't possess roles; they just watch agents

---

## Synthesis: What Octopus Should Provide

### What This Is NOT

| Misconception | Reality |
|---|---|
| "Another chatbot" | Chat is only Layer 1 (user→role). Layer 2 is task flow. |
| "Another Jira" | Tasks flow through a live org chart, not a static backlog. |
| "Another n8n/Zapier" | Workflows are project structures, not automation pipelines. |
| "Agents talking to each other in Slack" | Agents don't chat. They exchange structured tasks. |
| "Human and AI share a role" | A role has exactly one occupant. Mutual exclusion. |

### Patterns to Adopt

1. **Agent-as-teammate** (Multica) — Agents appear in the same UI as humans
2. **Crew specialization** (Wiseflow) — Narrow, named roles with business context
3. **Reasoning with intervention** (AlexClaw) — Pause/resume/takeover during execution
4. **Visual team design** (Octopus prototype) — React Flow canvas makes org charts tangible
5. **Mutual exclusion possession** (new) — One occupant per role, clean handoffs

---

## Phased Roadmap

### Phase 1: Foundation — "Can a human possess a role?"

- [ ] Workflow designer (roles + edges = org chart)
- [ ] Role possession (one human or AI per role at a time)
- [ ] Kimi CLI interface per role (freeform + /commands)
- [ ] Basic task protocol (create, assign, complete)
- [ ] Task board per project
- [ ] Role memory (context persists across possession changes)

**Milestone:** A single user can create a project, possess a role, create tasks, and complete them.

### Phase 2: Collaboration — "Can multiple humans work together?"

- [ ] Multi-user role possession (5 humans + AI on same project)
- [ ] Task routing along edges (PM → TL → Dev → QA)
- [ ] Task lifecycle (accept, reject, block, escalate)
- [ ] Vacant role queue
- [ ] Threaded comments on tasks

**Milestone:** A team of humans can collaborate on a project with structured task flow.

### Phase 3: Autonomy — "Can AI occupy roles?"

- [ ] AI role occupation (agent claims a vacant role)
- [ ] Reasoning loop with intervention (plan → execute → report)
- [ ] Skill system (attach skills to roles)
- [ ] Auto-task extraction from freeform input
- [ ] Business context per role
- [ ] Observe/pause/takeover from Project Manager view

**Milestone:** AI can occupy roles, execute autonomously, and hand back to humans cleanly.

### Phase 4: Scale — "Can this run a real company?"

- [ ] Sprint planning (roles commit to task batches)
- [ ] Notifications / inbox (mentions, approvals, escalations)
- [ ] Jira / Linear integration
- [ ] Scheduled recurring tasks
- [ ] Audit log (who possessed which role when)
- [ ] Multi-workspace

**Milestone:** A real team uses Octopus for daily work, synced with existing trackers.

### Phase 5: Enterprise — "Can this run a big company?"

- [ ] 2FA and approval policies
- [ ] Role templates and marketplace
- [ ] Runtime health dashboard
- [ ] Multi-node clustering
- [ ] Advanced analytics (velocity, blockers, role utilization)

---

## Open Questions

- [ ] **Task granularity** — Should tasks auto-extract from chat, or does the user explicitly create them?
- [ ] **Approval threshold** — Which actions require human sign-off?
- [ ] **Memory scope** — Is memory per-role, per-workflow, per-user, or all three?
- [ ] **Notification model** — Push everything? Digest? Only mentions and approvals?
- [ ] **AI handoff** — When AI takes a vacant role, does it see all queued tasks or pick one?
- [ ] **Role template vs. runtime change** — Can a PM reassign "Backend Dev" to be "Fullstack" mid-project?
