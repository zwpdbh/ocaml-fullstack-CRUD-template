(* Tests for Exercise 06: Telemetry Buffer *)

open Lwt.Syntax
open Learn_ocaml.Telemetry_buffer

let test_create_empty () =
  Lwt_main.run
    (let t = create ~max_events:10 () in
     let* c = count t in
     Alcotest.(check int) "initial count" 0 c;
     Lwt.return_unit)

let test_record_and_recent () =
  Lwt_main.run
    (let t = create ~max_events:10 () in
     let* () = record t ~source:"test" ~level:Info "first" in
     let* () = record t ~source:"test" ~level:Info "second" in
     let* recent = recent t ~limit:5 () in
     Alcotest.(check int) "has 2 events" 2 (List.length recent);
     Lwt.return_unit)

let test_ring_buffer_wrap () =
  Lwt_main.run
    (let t = create ~max_events:3 () in
     let* () = record t ~source:"test" ~level:Info "a" in
     let* () = record t ~source:"test" ~level:Info "b" in
     let* () = record t ~source:"test" ~level:Info "c" in
     let* () = record t ~source:"test" ~level:Info "d" in
     let* recent = recent t ~limit:5 () in
     Alcotest.(check int) "only 3 events kept" 3 (List.length recent);
     Alcotest.(check string) "oldest is b" "b" (List.hd recent).message;
     Lwt.return_unit)

let test_clear () =
  Lwt_main.run
    (let t = create ~max_events:10 () in
     let* () = record t ~source:"test" ~level:Info "msg" in
     let* () = clear t in
     let* c = count t in
     Alcotest.(check int) "cleared" 0 c;
     Lwt.return_unit)

let () =
  Alcotest.run "telemetry_buffer"
    [
      ( "basics",
        [
          Alcotest.test_case "create_empty" `Quick test_create_empty;
          Alcotest.test_case "record_and_recent" `Quick test_record_and_recent;
          Alcotest.test_case "ring_buffer_wrap" `Quick test_ring_buffer_wrap;
          Alcotest.test_case "clear" `Quick test_clear;
        ] );
    ]
