(* Exercise 02: Opaque IDs with Functors

   TODO: Implement the Make functor below.

   Key OCaml concepts to practice:
   - Functors: module Make () : S = struct ... end
   - Abstract types: [type t = string] inside the struct, but [type t] in the sig
   - The difference between (=) and a custom equal function

   HINT: The implementation is surprisingly short. The power comes from the
   type system, not the code.
*)

module type S = sig
  type t

  val wrap : string -> t
  val unwrap : t -> string
  val compare : t -> t -> int
  val equal : t -> t -> bool
  val pp : Format.formatter -> t -> unit
  val show : t -> string
end

(* TODO: Implement the Make functor.
   Each call to Make () creates a FRESH type [t], so IDs from different
   generated modules are incompatible at compile time. *)
module Make () : S = struct
  (* TODO: Define the type and all functions. *)
  type t = string

  let wrap x = x
  let unwrap x = x
  let compare = String.compare
  let equal = String.equal
  let pp fmt x = Format.fprintf fmt "%s" x
  let show x = x
end

(* TODO: Generate the pre-defined ID modules using Make. *)
module User_id = Make ()
module Task_id = Make ()
module Agent_id = Make ()
module Workflow_id = Make ()
