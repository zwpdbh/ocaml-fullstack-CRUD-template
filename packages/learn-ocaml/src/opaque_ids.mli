(** Exercise 02: Opaque IDs with Functors

    In Octopus, every entity (user, task, agent, workflow) has its own ID type.
    We use a functor to generate these so they are NOT interchangeable at
    compile time — passing a User_id where a Task_id is expected is a type
    error.

    Concepts practiced:
    - Functors (modules parameterized by other modules)
    - Abstract/opaque types
    - Module signatures (.mli files as contracts)
    - Phantom types (optional advanced follow-up) *)

(** The signature that every generated ID module will satisfy. *)
module type S = sig
  type t
  (** Opaque type — the internal representation is hidden. *)

  val wrap : string -> t
  (** Wrap a raw string into the opaque ID type. *)

  val unwrap : t -> string
  (** Unwrap an opaque ID back to its string representation. *)

  val compare : t -> t -> int
  (** Total ordering for use in sets and maps. *)

  val equal : t -> t -> bool
  (** Structural equality on IDs. *)

  val pp : Format.formatter -> t -> unit
  (** Pretty-printer for debugging. *)

  val show : t -> string
  (** String representation for logging. *)
end

module Make () : S
(** The functor that generates an ID module.

    Usage:
    {[
      module User_id = Make ()
      module Task_id = Make ()

      let uid = User_id.wrap "user_1"
      let tid = Task_id.wrap "task_1"

      (* This is a COMPILE ERROR: *)
      let bad = User_id.equal uid tid
    ]} *)

module User_id : S
(** Pre-defined ID modules for Octopus entities. *)

module Task_id : S
module Agent_id : S
module Workflow_id : S
