(* Exercise 05: String Parsing with Variants

   TODO: Implement parse and to_string.

   Key OCaml concepts to practice:
   - String.index_opt, String.sub, String.split_on_char
   - Pattern matching on strings
   - Variant construction
   - The "Parse, don't validate" idea: raw string → rich type

   HINT: For parsing, check if the first character is '/'.
   If so, extract the command name and optional argument.
*)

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
  | Unknown of string
  | Freeform of string

let parse input =
  ignore input;
  failwith "TODO: implement parse"

let to_string cmd =
  ignore cmd;
  failwith "TODO: implement to_string"
