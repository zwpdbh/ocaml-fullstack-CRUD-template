(** Exercise 05: String Parsing with Variants

    The CLI accepts commands like "/accept", "/reject reason", "/submit". We
    need to parse raw strings into a typed command representation.

    Concepts practiced:
    - String splitting and manipulation
    - Variant types for representing parsed commands
    - "Parse, don't validate" philosophy
    - Exhaustive pattern matching on parsed results *)

type t =
  | Accept
  | Reject of string
  | Delegate of string
  | Ask of string
  | Submit
  | Block of string
  | Unblock
  | Recall
  | Escalate
  | Tasks
  | Graph
  | Unknown of string  (** A command we don't recognize. *)
  | Freeform of string  (** Not a command at all — just a regular message. *)

val parse : string -> t
(** [parse input] classifies the input string into a typed command.

    Rules:
    - If input starts with "/", it's a command. Split on first space.
    - "/accept" → Accept
    - "/reject <reason>" → Reject reason
    - "/delegate <role>" → Delegate role
    - "/ask <question>" → Ask question
    - "/submit" → Submit
    - "/block <reason>" → Block reason
    - "/unblock" → Unblock
    - "/recall" → Recall
    - "/escalate" → Escalate
    - "/tasks" → Tasks
    - "/graph" → Graph
    - Any other "/<cmd>" → Unknown cmd
    - Input without leading "/" → Freeform input

    HINT: String.split_on_char or String.index_opt are useful here. *)

val to_string : t -> string
(** Convert a parsed command back to a human-readable description.

    Used for logging and debugging. *)
