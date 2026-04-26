(* Tests for Exercise 05: Command Parser *)

open Learn_ocaml.Command_parser

let test_accept () =
  let cmd = parse "/accept" in
  Alcotest.(check bool) "accept" true (cmd = Accept)

let test_reject () =
  let cmd = parse "/reject scope too large" in
  match cmd with
  | Reject r -> Alcotest.(check string) "reject reason" "scope too large" r
  | _ -> Alcotest.fail "expected Reject"

let test_freeform () =
  let cmd = parse "Hello, this is a message" in
  match cmd with
  | Freeform msg ->
      Alcotest.(check string) "freeform" "Hello, this is a message" msg
  | _ -> Alcotest.fail "expected Freeform"

let test_unknown () =
  let cmd = parse "/dance" in
  match cmd with
  | Unknown u -> Alcotest.(check string) "unknown" "dance" u
  | _ -> Alcotest.fail "expected Unknown"

let test_delegate () =
  let cmd = parse "/delegate Backend Dev" in
  match cmd with
  | Delegate d -> Alcotest.(check string) "delegate" "Backend Dev" d
  | _ -> Alcotest.fail "expected Delegate"

let test_to_string () =
  Alcotest.(check string) "accept" "accept" (to_string Accept);
  Alcotest.(check string) "reject" "reject: bad" (to_string (Reject "bad"));
  Alcotest.(check string)
    "freeform" "freeform: hello"
    (to_string (Freeform "hello"))

let () =
  Alcotest.run "command_parser"
    [
      ( "parse",
        [
          Alcotest.test_case "accept" `Quick test_accept;
          Alcotest.test_case "reject" `Quick test_reject;
          Alcotest.test_case "freeform" `Quick test_freeform;
          Alcotest.test_case "unknown" `Quick test_unknown;
          Alcotest.test_case "delegate" `Quick test_delegate;
        ] );
      ("to_string", [ Alcotest.test_case "roundtrip" `Quick test_to_string ]);
    ]
