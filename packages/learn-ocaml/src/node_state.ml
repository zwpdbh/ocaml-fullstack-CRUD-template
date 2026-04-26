(* Exercise 01: Sum Types and State Machines

   TODO: Implement the functions below using pattern matching.

   Key OCaml concepts to practice:
   - Variant pattern matching (match ... with)
   - Result.t for error propagation
   - Record field access and construction
   - The '_' wildcard (use sparingly — prefer exhaustive matches)

   HINT: Start with the query functions (is_vacant, is_human_driven, etc.)
   to get comfortable with pattern matching, then move to transitions.
*)

type user_id = string
type agent_id = string
type task_id = string

type lifecycle =
  | Idle
  | Pending of task_id
  | Working of task_id
  | Blocked of task_id * string
  | In_review of task_id

type t =
  | Vacant
  | Human_driven of { user : user_id; lifecycle : lifecycle }
  | AI_driven of {
      ai : agent_id;
      observer : user_id option;
      lifecycle : lifecycle;
    }

let claim_by_human state ~user =
  ignore (state, user);
  failwith "TODO: implement claim_by_human"

let claim_by_ai state ~ai =
  ignore (state, ai);
  failwith "TODO: implement claim_by_ai"

let release state =
  ignore state;
  failwith "TODO: implement release"

let observe state ~user =
  ignore (state, user);
  failwith "TODO: implement observe"

let takeover state ~user =
  ignore (state, user);
  failwith "TODO: implement takeover"

let task_arrives state task =
  ignore (state, task);
  failwith "TODO: implement task_arrives"

let accept state =
  ignore state;
  failwith "TODO: implement accept"

let reject state ~reason =
  ignore (state, reason);
  failwith "TODO: implement reject"

let submit state =
  ignore state;
  failwith "TODO: implement submit"

let block state ~reason =
  ignore (state, reason);
  failwith "TODO: implement block"

let unblock state =
  ignore state;
  failwith "TODO: implement unblock"

let recall state =
  ignore state;
  failwith "TODO: implement recall"

let is_vacant state =
  ignore state;
  failwith "TODO: implement is_vacant"

let is_human_driven state =
  ignore state;
  failwith "TODO: implement is_human_driven"

let is_ai_driven state =
  ignore state;
  failwith "TODO: implement is_ai_driven"

let current_task state =
  ignore state;
  failwith "TODO: implement current_task"
