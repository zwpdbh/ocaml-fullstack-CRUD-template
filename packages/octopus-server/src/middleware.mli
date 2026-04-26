(** Request tracing middleware.

    Attaches a unique request ID to every HTTP request and records
    start/completion events to the telemetry journal.

    Usage:
    {[
      Dream.logger @@ Middleware.trace telemetry @@ handler
    ]} *)

val trace :
  Octopus_core.Telemetry.t ->
  (Dream.request -> Dream.response Lwt.t) ->
  Dream.request ->
  Dream.response Lwt.t
