# Coding Conventions — Quick Reference

Distilled from AGENTS.md. Read this when writing or reviewing OCaml code in this project.

## Golden Rules

1. **If a bad state is possible, make it unrepresentable.** Use the type system.
2. **Use `Result.t` and `Option.t`, not exceptions.**
3. **Always run `dune build` after making changes.** The LSP can lag.

## Error Handling

```ocaml
(* CORRECT *)
let parse_id s =
  if String.length s > 0 then Ok (Id.User.wrap s)
  else Error "user_id cannot be empty"

(* WRONG — exceptions bypass the type system *)
let parse_id s =
  if String.length s = 0 then failwith "empty id"
  else Id.User.wrap s
```

In Lwt, propagate explicitly:

```ocaml
open Lwt.Syntax

let fetch_user db id :
    (user, string) Result.t Lwt.t =
  let* result = Db.query_user db id in
  match result with
  | Ok rows -> Lwt.return_ok rows
  | Error e -> Lwt.return_error (Caqti_error.show e)
```

## Opaque IDs

Never pass raw strings as IDs. Always use the `Id` module:

```ocaml
module User = Id.Make ()
module Order = Id.Make ()

let route_order ~(user_id : Id.User.t) ~(order_id : Id.Order.t) = ...
```

## Records vs Tuples

Prefer records for >2 fields:

```ocaml
(* CORRECT *)
type connection_info = { host : string; port : int; database : string }

(* WRONG — what does the 3rd string mean? *)
let connect (host, port, db) = ...
```

## Lwt Concurrency

Use `Lwt_mutex` for shared mutable state:

```ocaml
type registry = {
  items : (string, item) Hashtbl.t;
  lock : Lwt_mutex.t;
}

let register reg key value =
  Lwt_mutex.with_lock reg.lock (fun () ->
    Hashtbl.replace reg.items key value;
    Lwt.return_unit)
```

Use `let*` binds, not callback pyramids:

```ocaml
(* CORRECT *)
let* body = Dream.body req in
let* parsed = parse_json body |> Lwt.return in
...

(* WRONG *)
Dream.body req >>= fun body ->
parse_json body |> Lwt.return >>= fun parsed ->
...
```

## Naming Conventions

| Kind | Convention | Example |
|---|---|---|
| Modules | PascalCase | `User_api`, `Token_manager` |
| Types | snake_case | `user_status`, `connection_info` |
| Values / functions | snake_case | `find_user`, `route_message` |
| Constructors | PascalCase | `Active`, `Banned` |
| Polymorphic variants | backtick + snake_case | `` `Active ``, `` `User_not_found `` |
| IDs | module.t | `Id.User.t`, `Id.Order.t` |

## Anti-Patterns (NEVER)

- `Obj.magic` — breaks type safety
- `assert false` as catch-all — crashes on new variants
- Global mutable state (`let global_db = ref None`) — pass state explicitly
- String concatenation for SQL — SQL injection risk
- Using `=` for structural equality on complex types — can throw or loop
- Ignoring Lwt errors with `Lwt.catch` as default control flow
- `Lwt_main.run` inside libraries — belongs only in `main.ml`

## JSON Serialization

Derive with `ppx_deriving_yojson`. Never write manual `Yojson.Safe.t` constructors.

```ocaml
(* CORRECT *)
type node = {
  id : Node_id.t;
  role_name : string;
  skills : string list;
} [@@deriving yojson]

(* WRONG — manual, error-prone, drifts from types *)
let node_to_json n = `Assoc [ ... ]
```

Opaque ID modules (`Id.Make ()`) must expose `to_yojson` / `of_yojson` in their `.mli` so derived serializers can use them:

```ocaml
(* id.mli *)
module type S = sig
  type t
  val to_yojson : t -> Yojson.Safe.t
  val of_yojson : Yojson.Safe.t -> (t, string) Result.t
end

(* id.ml *)
module Make () : S = struct
  type t = string
  let to_yojson x = `String x
  let of_yojson = function `String s -> Ok s | _ -> Error "Expected string"
  let wrap x = x
  let unwrap x = x
end
```

## Interface Files

Always write `.mli` files for public APIs. The interface is the contract.

## Exhaustive Pattern Matching

Never use catch-all patterns when you can enumerate cases:

```ocaml
(* CORRECT — compiler warns when new variant added *)
let string_of_status = function
  | `Active -> "active"
  | `Inactive -> "inactive"
  | `Banned -> "banned"

(* WRONG *)
let string_of_status = function
  | `Active -> "active"
  | _ -> "unknown"
```

## `open` Usage

Use `open` sparingly. Prefer local `let open Module in` or `Module.(...)`.
