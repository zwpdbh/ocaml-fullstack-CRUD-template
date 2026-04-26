module type S = sig
  type t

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

module Make () : S = struct
  type t = string

  let to_yojson x = `String x
  let of_yojson = function
    | `String s -> Ok s
    | _ -> Error "Expected string"

  let wrap x = x
  let unwrap x = x
  let compare = String.compare
  let equal = String.equal
  let hash = Hashtbl.hash
  let pp fmt x = Format.fprintf fmt "%s" x
  let show x = x
end

module Workflow = Make ()
module Node = Make ()
module Edge = Make ()
module Message = Make ()
module User = Make ()
module Token = Make ()
module Skill = Make ()
module Task = Make ()
module Conversation = Make ()
