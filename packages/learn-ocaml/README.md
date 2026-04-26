# Learn OCaml by Building Octopus

A progressive exercise pack that teaches OCaml through the real abstractions used in the Octopus project. Each module focuses on one concept, with stubbed implementations and failing tests. Your job: make the tests pass.

## How to Use This

1. **Pick an exercise** from the list below (start with Exercise 01 if you're new)
2. **Read the `.mli` file** — it tells you what to implement
3. **Open the `.ml` file** — you'll see `TODO` comments and `failwith` stubs
4. **Run the tests** — `dune test -p learn-ocaml` from the project root
5. **Iterate** — implement, test, refactor

Work through them in order. Each exercise builds on concepts from the previous ones.

---

## Exercise Index (Easiest → Hardest)

### 01 — Node State Machine (`src/node_state.ml`)
**Concepts:** Sum types, pattern matching, `Result.t`
**What you build:** The core state machine for Octopus roles — `Vacant | Human_driven | AI_driven`, with lifecycle transitions.
**Why first:** No external libraries. Pure OCaml. Teaches the most important pattern in the codebase.
**Time estimate:** 30–45 min

---

### 02 — Opaque IDs (`src/opaque_ids.ml`)
**Concepts:** Functors, abstract types, module signatures
**What you build:** A `Make ()` functor that generates unique ID types so `User_id.t` and `Task_id.t` are never interchangeable.
**Why second:** Builds on modules from Exercise 01. Very short implementation, but deep type-system lesson.
**Time estimate:** 15–20 min

---

### 03 — Task Protocol (`src/task_protocol.ml`)
**Concepts:** Records, validation, JSON with Yojson
**What you build:** A structured task type with input validation and JSON round-trip serialization.
**Why third:** Records are the bread and butter of OCaml data modeling. JSON is how Octopus communicates.
**Time estimate:** 30–45 min

---

### 04 — Workflow Graph (`src/workflow_graph.ml`)
**Concepts:** Hashtbl/Map, graph algorithms, recursion
**What you build:** A directed graph with nodes, edges, reachability queries, and topological sort.
**Why fourth:** Applies record types and pattern matching to a real algorithmic problem.
**Time estimate:** 45–60 min

---

### 05 — Command Parser (`src/command_parser.ml`)
**Concepts:** String manipulation, variant types, "parse don't validate"
**What you build:** Parse CLI input like `/accept`, `/reject bad scope`, `Hello world` into a typed command variant.
**Why fifth:** String processing is everywhere. This teaches defensive parsing.
**Time estimate:** 20–30 min

---

### 06 — Telemetry Buffer (`src/telemetry_buffer.ml`)
**Concepts:** Lwt, `Lwt_mutex`, mutable state, arrays
**What you build:** A thread-safe ring buffer for storing telemetry events.
**Why last:** The only exercise requiring Lwt (concurrency). Builds on everything else.
**Time estimate:** 45–60 min

---

## Quick Commands

```bash
# Build the learn package
dune build -p learn-ocaml

# Run all learn-ocaml tests
dune test -p learn-ocaml

# Run a specific test file
dune exec packages/learn-ocaml/test/test_node_state.exe

# Format your code
dune build @fmt --auto-promote
```

---

## Tips

- **Start with the `.mli` files.** They are the contract. Read them carefully before writing any code.
- **Use the REPL (utop).** Load your module with `#use "src/node_state.ml";;` and experiment.
- **Exhaustive pattern matching is your friend.** The compiler tells you what cases you're missing.
- **When stuck, look at the tests.** They show exactly what behavior is expected.
- **Check the main project.** Many of these exercises mirror real modules in `packages/octopus-core/` and `packages/octopus-server/`. Compare your solution to the production code once you've solved it.
