(** Exercise 01: Sum Types and State Machines

    This module models the core abstraction of Octopus: a node (role) in the
    workflow graph can be vacant, occupied by a human, or occupied by an AI.

    Concepts practiced:
    - Variant types (sum types)
    - Exhaustive pattern matching
    - Record types
    - Result.t for error handling
    - Making illegal states unrepresentable *)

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

(** {2 Occupancy transitions} *)

val claim_by_human : t -> user:user_id -> (t, string) result
(** [claim_by_human state ~user] transitions [Vacant] → [Human_driven]. Returns
    [Error] if the role is already occupied. *)

val claim_by_ai : t -> ai:agent_id -> (t, string) result
(** [claim_by_ai state ~ai] transitions [Vacant] → [AI_driven]. Returns [Error]
    if the role is already occupied. *)

val release : t -> (t, string) result
(** [release state] transitions any occupied state → [Vacant]. Returns [Error]
    if already vacant. *)

(** {2 Observer transitions (AI-driven roles only)} *)

val observe : t -> user:user_id -> (t, string) result
(** [observe state ~user] sets the observer on an [AI_driven] role. Returns
    [Error] if the role is not AI-driven. *)

val takeover : t -> user:user_id -> (t, string) result
(** [takeover state ~user] transitions [AI_driven] with observer →
    [Human_driven]. Returns [Error] if the user is not the current observer. *)

(** {2 Task lifecycle transitions} *)

val task_arrives : t -> task_id -> (t, string) result
(** [task_arrives state task] transitions [Idle] → [Pending] for the given task.
    Returns [Error] if the role is vacant. *)

val accept : t -> (t, string) result
(** [accept state] transitions [Pending] → [Working]. *)

val reject : t -> reason:string -> (t, string) result
(** [reject state ~reason] transitions [Pending] → [Idle]. *)

val submit : t -> (t, string) result
(** [submit state] transitions [Working] → [In_review]. *)

val block : t -> reason:string -> (t, string) result
(** [block state ~reason] transitions [Working] → [Blocked]. *)

val unblock : t -> (t, string) result
(** [unblock state] transitions [Blocked] → [Working]. *)

val recall : t -> (t, string) result
(** [recall state] transitions [In_review] → [Working]. *)

(** {2 Queries} *)

val is_vacant : t -> bool
val is_human_driven : t -> bool
val is_ai_driven : t -> bool
val current_task : t -> task_id option
