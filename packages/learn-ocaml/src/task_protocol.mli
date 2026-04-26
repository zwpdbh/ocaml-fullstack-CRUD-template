(** Exercise 03: Records, Validation, and JSON

    Tasks are the structured messages that flow between roles in Octopus. They
    must be validated before creation and serializable to JSON.

    Concepts practiced:
    - Record types
    - Input validation with Result.t
    - Yojson for encoding/decoding
    - Custom error types *)

type priority = Low | Medium | High | Critical

type t = {
  id : string;
  title : string;
  description : string;
  acceptance_criteria : string list;
  deadline : string option;
      (** ISO 8601 date, e.g. "2026-05-15". None means no deadline. *)
  priority : priority;
  assignee : string;
      (** The role name this task is assigned to, e.g. "Backend Dev". *)
}

(** {2 Validation} *)

val create :
  title:string ->
  ?description:string ->
  ?acceptance_criteria:string list ->
  ?deadline:string ->
  ?priority:priority ->
  assignee:string ->
  unit ->
  (t, string) result
(** [create ~title ~assignee ()] validates and creates a task.

    Validation rules:
    - [title] must be non-empty and <= 200 chars
    - [description] defaults to "" if not provided
    - [deadline] if provided, must match YYYY-MM-DD format
    - [assignee] must be non-empty

    Returns [Error "..."] with a descriptive message if validation fails. *)

(** {2 JSON Serialization} *)

val to_json : t -> Yojson.Safe.t
(** Convert a task to JSON.

    Expected shape:
    {[
      {
        "id": "task_001",
        "title": "Implement auth",
        "description": "...",
        "acceptance_criteria": ["...", "..."],
        "deadline": "2026-05-15",
        "priority": "high",
        "assignee": "Backend Dev"
      }
    ]} *)

val of_json : Yojson.Safe.t -> (t, string) result
(** Parse a task from JSON. Returns [Error] if the JSON is malformed or missing
    required fields. *)

(** {2 Utilities} *)

val is_overdue : t -> now:string -> bool
(** [is_overdue task ~now] returns true if the task has a deadline that is
    earlier than [now] (both ISO 8601 strings).

    HINT: String.compare works for ISO 8601 dates. *)
