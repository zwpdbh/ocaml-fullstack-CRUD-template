(** Domain types for Octopus.

    These types are local to the OCaml backend and do not cross the wire. Wire
    protocol types are generated from [protocol.atd] as [Protocol_t]. *)

(** How a message is routed between nodes. *)
type routing_mode =
  | SelfReflect  (** Agent messages itself *)
  | Broadcast  (** Message goes to all connected nodes *)
  | Mention of Id.Node.t  (** Direct message to a specific node *)

(** Lifecycle status of an agent connection from the GUI's perspective. *)
type agent_status = Disconnected | Connecting | Connected | Error of string

module Protocol = Protocol_t
(** Re-export generated protocol types for convenience. *)
