(** Opaque identifier modules.

    Use [Id.Make ()] to generate a fresh opaque ID type for any entity. This
    prevents accidentally mixing IDs of different entities at the type level.

    Example:
    {[
      module Workflow = Id.Make ()
      module Node = Id.Make ()

      let route ~(workflow_id : Workflow.t) ~(node_id : Node.t) = ...
    ]} *)

module type S = sig
  type t
  (** Opaque identifier type. *)

  val wrap : string -> t
  val unwrap : t -> string
  val compare : t -> t -> int
  val equal : t -> t -> bool
  val hash : t -> int
  val pp : Format.formatter -> t -> unit
  val show : t -> string

  val to_yojson : t -> Yojson.Safe.t
  val of_yojson : Yojson.Safe.t -> (t, string) Result.t
end

module Make () : S
(** Generate a fresh opaque ID module. *)

module Workflow : S
module Node : S
module Edge : S
module Message : S
module User : S
module Token : S
module Skill : S
module Task : S
module Conversation : S
