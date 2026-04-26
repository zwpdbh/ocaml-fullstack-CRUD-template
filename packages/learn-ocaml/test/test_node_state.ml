(* Tests for Exercise 01: Node State Machine *)

open Learn_ocaml.Node_state

let ( let* ) r f = match r with Ok x -> f x | Error e -> Alcotest.fail e

let test_claim_and_release () =
  let state = Vacant in
  let* s1 = claim_by_human state ~user:"alice" in
  Alcotest.(check bool) "claimed by human" true (is_human_driven s1);
  let* s2 = release s1 in
  Alcotest.(check bool) "released to vacant" true (is_vacant s2);
  ()

let test_double_claim_fails () =
  let* s1 = claim_by_human Vacant ~user:"alice" in
  match claim_by_human s1 ~user:"bob" with
  | Ok _ -> Alcotest.fail "double claim should fail"
  | Error _ -> ()

let test_task_lifecycle () =
  let* s1 = claim_by_human Vacant ~user:"alice" in
  let* s2 = task_arrives s1 "task_1" in
  Alcotest.(check (option string))
    "task pending" (Some "task_1") (current_task s2);
  let* s3 = accept s2 in
  Alcotest.(check (option string))
    "task working" (Some "task_1") (current_task s3);
  let* s4 = submit s3 in
  Alcotest.(check (option string))
    "task in review" (Some "task_1") (current_task s4);
  let* s5 = recall s4 in
  Alcotest.(check (option string))
    "task back to working" (Some "task_1") (current_task s5);
  ()

let test_ai_observer () =
  let* s1 = claim_by_ai Vacant ~ai:"backend_1" in
  Alcotest.(check bool) "ai driven" true (is_ai_driven s1);
  let* s2 = observe s1 ~user:"bob" in
  let* s3 = takeover s2 ~user:"bob" in
  Alcotest.(check bool) "human took over" true (is_human_driven s3);
  ()

let test_vacant_no_task () =
  match task_arrives Vacant "task_1" with
  | Ok _ -> Alcotest.fail "task cannot arrive at vacant role"
  | Error _ -> ()

let () =
  Alcotest.run "node_state"
    [
      ( "basics",
        [
          Alcotest.test_case "claim_and_release" `Quick test_claim_and_release;
          Alcotest.test_case "double_claim_fails" `Quick test_double_claim_fails;
          Alcotest.test_case "task_lifecycle" `Quick test_task_lifecycle;
          Alcotest.test_case "ai_observer" `Quick test_ai_observer;
          Alcotest.test_case "vacant_no_task" `Quick test_vacant_no_task;
        ] );
    ]
