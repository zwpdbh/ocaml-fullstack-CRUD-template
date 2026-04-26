(* Introspection and debug endpoints for Octopus.

   These endpoints expose runtime state in a structured format
   suitable for LLM agents and human developers to inspect.

   Routes:
   - GET /debug/events        Recent telemetry events (JSON)
   - GET /debug/health        Extended health check (JSON)
   - GET /debug/stats         System counters (JSON)
*)

open Lwt.Syntax

let uptime = Unix.gettimeofday ()

let events_handler telemetry req =
  let limit =
    match Dream.query req "limit" with
    | Some n -> ( try int_of_string n with _ -> 50)
    | None -> 50
  in
  let* events = Octopus_core.Telemetry.recent telemetry ~limit () in
  let json = Octopus_core.Telemetry.events_to_json events in
  Dream.json (Yojson.Safe.to_string json)

let health_handler telemetry _req =
  let now = Unix.gettimeofday () in
  let uptime_sec = now -. uptime in
  let* events_recorded = Octopus_core.Telemetry.count telemetry in

  let health =
    `Assoc
      [
        ("status", `String "ok");
        ("service", `String "octopus-server");
        ("uptime_seconds", `Float uptime_sec);
        ("events_recorded", `Int events_recorded);
        ("timestamp", `Float now);
      ]
  in
  Dream.json (Yojson.Safe.to_string health)

let stats_handler telemetry _req =
  let* events_recorded = Octopus_core.Telemetry.count telemetry in
  let stats =
    `Assoc
      [
        ("events_recorded", `Int events_recorded);
        ("timestamp", `Float (Unix.gettimeofday ()));
      ]
  in
  Dream.json (Yojson.Safe.to_string stats)

let routes telemetry =
  [
    Dream.get "/debug/events" (events_handler telemetry);
    Dream.get "/debug/health" (health_handler telemetry);
    Dream.get "/debug/stats" (stats_handler telemetry);
  ]
