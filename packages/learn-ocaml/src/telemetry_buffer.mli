(** Exercise 06: Lwt and Mutable State Done Right

    A telemetry ring buffer stores the last N events. In Octopus, this is used
    for observability. We use Lwt_mutex to make it thread-safe.

    Concepts practiced: Lwt syntax, Lwt_mutex, mutable records, arrays as ring
    buffers, unit testing Lwt code. *)

type level = Debug | Info | Warn | Error

type event = {
  timestamp : float;
  level : level;
  source : string;
  message : string;
}

type t
(** Abstract type for the telemetry buffer. *)

val create : ?max_events:int -> unit -> t
(** [create ~max_events ()] creates a new ring buffer. [max_events] defaults to
    100. *)

val record : t -> source:string -> level:level -> string -> unit Lwt.t
(** [record buffer ~source ~level message] adds an event to the buffer. If the
    buffer is full, the oldest event is overwritten.

    This operation is atomic thanks to Lwt_mutex. *)

val recent : t -> ?limit:int -> unit -> event list Lwt.t
(** [recent buffer ~limit ()] returns the most recent events. [limit] defaults
    to [max_events]. Events are returned oldest-first. *)

val count : t -> int Lwt.t
(** [count buffer] returns the number of events currently stored. *)

val clear : t -> unit Lwt.t
(** [clear buffer] removes all events. *)
