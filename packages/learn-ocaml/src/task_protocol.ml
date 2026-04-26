(* Exercise 03: Records, Validation, and JSON

   TODO: Implement validation, JSON encoding/decoding, and utility functions.

   Key OCaml concepts to practice:
   - Record construction and field access
   - String manipulation and validation
   - Yojson.Safe.t construction and pattern matching
   - Option type handling

   HINT: For JSON, use `Assoc [("key", value); ...]` and pattern match
   on `Assoc fields` when parsing.
*)

type priority = Low | Medium | High | Critical

type t = {
  id : string;
  title : string;
  description : string;
  acceptance_criteria : string list;
  deadline : string option;
  priority : priority;
  assignee : string;
}

let create ~title ?(description = "") ?(acceptance_criteria = []) ?deadline
    ?(priority = Medium) ~assignee () =
  ignore (title, description, acceptance_criteria, deadline, priority, assignee);
  failwith "TODO: implement create with validation"

let to_json task =
  ignore task;
  failwith "TODO: implement to_json"

let of_json json =
  ignore json;
  failwith "TODO: implement of_json"

let is_overdue task ~now =
  ignore (task, now);
  failwith "TODO: implement is_overdue"
