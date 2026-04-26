(** Runtime telemetry and introspection for Octopus.

    Provides a structured event journal with a bounded ring buffer, designed to
    be queryable by LLM agents and human developers alike.

    All operations are Lwt-safe and protected by an internal mutex.

    Usage:
    {[
      let telemetry = Telemetry.create ~max_events:2000 () in
      let* () = Telemetry.info telemetry ~source:"workflow_api" "Created workflow"
        ~data:[("id", "wf_1"); ("name", "Customer Bot")]
      in
      let* events = Telemetry.recent telemetry ~limit:50 () in
      ...
    ]} *)

type level = Debug | Info | Warn | Error

type event = {
  timestamp : float;
  level : level;
  source : string;
  message : string;
  data : (string * string) list;
}

type t
(** Opaque telemetry handle. Create with {!create}. *)

val create : ?max_events:int -> unit -> t
(** Create a new telemetry instance with the given ring buffer size. Default is
    1000 events. *)

val record :
  t ->
  source:string ->
  level:level ->
  ?data:(string * string) list ->
  string ->
  unit Lwt.t
(** Record an event. Safe to call from any Lwt context. *)

val debug :
  t -> source:string -> ?data:(string * string) list -> string -> unit Lwt.t

val info :
  t -> source:string -> ?data:(string * string) list -> string -> unit Lwt.t

val warn :
  t -> source:string -> ?data:(string * string) list -> string -> unit Lwt.t

val error :
  t -> source:string -> ?data:(string * string) list -> string -> unit Lwt.t

val recent : t -> ?limit:int -> unit -> event list Lwt.t
(** Retrieve the most recent [limit] events (default 100). *)

val count : t -> int Lwt.t
(** Total number of events recorded since creation. *)

val event_to_json : event -> Yojson.Safe.t
(** Convert a single event to JSON. *)

val events_to_json : event list -> Yojson.Safe.t
(** Convert a list of events to a JSON array. *)
