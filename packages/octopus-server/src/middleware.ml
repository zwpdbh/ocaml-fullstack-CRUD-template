(* Request tracing middleware for Octopus.
   Attaches a unique request ID to every HTTP request and records
   start / completion events to the telemetry journal. *)

open Lwt.Syntax

let generate_id () =
  let ts = Unix.gettimeofday () in
  let rand = Random.int 1_000_000 in
  Printf.sprintf "req_%014.0f_%06d" (ts *. 1_000_000.) rand

let trace telemetry handler req =
  let req_id = generate_id () in
  let start = Unix.gettimeofday () in
  let method_str = Dream.method_to_string (Dream.method_ req) in
  let target = Dream.target req in

  let* () =
    Octopus_core.Telemetry.info telemetry ~source:"http"
      ~data:[ ("req_id", req_id); ("method", method_str); ("path", target) ]
      "Request started"
  in

  let* response = handler req in
  let duration_ms = (Unix.gettimeofday () -. start) *. 1000.0 in
  let status = Dream.status response |> Dream.status_to_int |> string_of_int in

  let* () =
    Octopus_core.Telemetry.info telemetry ~source:"http"
      ~data:
        [
          ("req_id", req_id);
          ("method", method_str);
          ("path", target);
          ("status", status);
          ("duration_ms", Printf.sprintf "%.2f" duration_ms);
        ]
      "Request completed"
  in

  Lwt.return response
