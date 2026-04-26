(** Introspection and debug endpoints.

    Exposes runtime state in a structured format suitable for LLM agents and
    human developers to inspect.

    Routes:
    - [GET /debug/events] — Recent telemetry events (JSON)
    - [GET /debug/health] — Extended health check (JSON)
    - [GET /debug/stats] — System counters (JSON) *)

val routes : Octopus_core.Telemetry.t -> Dream.route list
