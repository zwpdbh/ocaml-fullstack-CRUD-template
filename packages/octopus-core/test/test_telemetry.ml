open Lwt.Syntax
open Octopus_core

let test_create () =
  Lwt_main.run
    (let t = Telemetry.create ~max_events:10 () in
     let* count = Telemetry.count t in
     Alcotest.(check int) "new telemetry has 0 events" 0 count;
     Lwt.return_unit)

let test_record_and_recent () =
  Lwt_main.run
    (let t = Telemetry.create ~max_events:10 () in
     let* () = Telemetry.info t ~source:"test" "first" in
     let* () = Telemetry.info t ~source:"test" "second" in
     let* recent = Telemetry.recent t ~limit:5 () in
     Alcotest.(check int) "has 2 events" 2 (List.length recent);
     let* count = Telemetry.count t in
     Alcotest.(check int) "count is 2" 2 count;
     Lwt.return_unit)

let test_ring_buffer_wrap () =
  Lwt_main.run
    (let t = Telemetry.create ~max_events:3 () in
     let* () = Telemetry.info t ~source:"test" "a" in
     let* () = Telemetry.info t ~source:"test" "b" in
     let* () = Telemetry.info t ~source:"test" "c" in
     let* () = Telemetry.info t ~source:"test" "d" in
     let* recent = Telemetry.recent t ~limit:5 () in
     Alcotest.(check int) "only 3 events kept" 3 (List.length recent);
     Alcotest.(check string) "oldest is b" "b" (List.hd recent).message;
     Alcotest.(check string)
       "newest is d" "d" (List.hd (List.rev recent)).message;
     Lwt.return_unit)

let test_levels () =
  Lwt_main.run
    (let t = Telemetry.create ~max_events:10 () in
     let* () = Telemetry.debug t ~source:"test" "debug msg" in
     let* () = Telemetry.info t ~source:"test" "info msg" in
     let* () = Telemetry.warn t ~source:"test" "warn msg" in
     let* () = Telemetry.error t ~source:"test" "error msg" in
     let* recent = Telemetry.recent t ~limit:4 () in
     Alcotest.(check int) "all 4 levels recorded" 4 (List.length recent);
     Lwt.return_unit)

let test_json_roundtrip () =
  Lwt_main.run
    (let t = Telemetry.create ~max_events:10 () in
     let* () =
       Telemetry.info t ~source:"workflow_api"
         ~data:[ ("id", "wf_1"); ("name", "test") ]
         "Created workflow"
     in
     let* events = Telemetry.recent t ~limit:1 () in
     match events with
     | [ e ] -> (
         let json = Telemetry.event_to_json e in
         match json with
         | `Assoc fields ->
             Alcotest.(check string)
               "source" "workflow_api"
               (List.assoc "source" fields |> Yojson.Safe.Util.to_string);
             Alcotest.(check string)
               "message" "Created workflow"
               (List.assoc "message" fields |> Yojson.Safe.Util.to_string);
             Lwt.return_unit
         | _ -> Alcotest.fail "expected Assoc")
     | _ -> Alcotest.fail "expected 1 event")

let test_concurrent_records () =
  Lwt_main.run
    (let t = Telemetry.create ~max_events:100 () in
     let* () =
       Lwt.join
         (List.init 50 (fun i ->
              Telemetry.info t ~source:"test" (Printf.sprintf "msg_%d" i)))
     in
     let* count = Telemetry.count t in
     Alcotest.(check int) "all 50 concurrent events recorded" 50 count;
     Lwt.return_unit)

let () =
  Alcotest.run "telemetry"
    [
      ( "basics",
        [
          Alcotest.test_case "create" `Quick test_create;
          Alcotest.test_case "record_and_recent" `Quick test_record_and_recent;
          Alcotest.test_case "ring_buffer_wrap" `Quick test_ring_buffer_wrap;
          Alcotest.test_case "levels" `Quick test_levels;
          Alcotest.test_case "json_roundtrip" `Quick test_json_roundtrip;
          Alcotest.test_case "concurrent_records" `Quick test_concurrent_records;
        ] );
    ]
