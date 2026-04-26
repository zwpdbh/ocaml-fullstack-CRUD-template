(* Tests for Exercise 03: Task Protocol *)

open Learn_ocaml.Task_protocol

let test_create_valid () =
  match
    create ~title:"Implement auth" ~assignee:"Backend Dev"
      ~deadline:"2026-05-15" ()
  with
  | Ok task ->
      Alcotest.(check string) "title" "Implement auth" task.title;
      Alcotest.(check string) "assignee" "Backend Dev" task.assignee
  | Error e -> Alcotest.fail ("unexpected error: " ^ e)

let test_create_empty_title () =
  match create ~title:"" ~assignee:"Backend Dev" () with
  | Ok _ -> Alcotest.fail "empty title should fail"
  | Error _ -> ()

let test_create_invalid_deadline () =
  match create ~title:"Test" ~assignee:"Dev" ~deadline:"not-a-date" () with
  | Ok _ -> Alcotest.fail "invalid deadline should fail"
  | Error _ -> ()

let test_json_roundtrip () =
  let task =
    match
      create ~title:"Test task" ~description:"A test"
        ~acceptance_criteria:[ "crit 1"; "crit 2" ] ~priority:High
        ~assignee:"QA" ()
    with
    | Ok t -> t
    | Error e -> Alcotest.fail ("create failed: " ^ e)
  in
  let json = to_json task in
  match of_json json with
  | Ok task2 ->
      Alcotest.(check string) "title roundtrip" task.title task2.title;
      Alcotest.(check string) "assignee roundtrip" task.assignee task2.assignee
  | Error e -> Alcotest.fail ("of_json failed: " ^ e)

let test_is_overdue () =
  let task =
    match
      create ~title:"Old task" ~assignee:"Dev" ~deadline:"2020-01-01" ()
    with
    | Ok t -> t
    | Error e -> Alcotest.fail e
  in
  Alcotest.(check bool) "overdue" true (is_overdue task ~now:"2026-01-01");
  Alcotest.(check bool) "not overdue" false (is_overdue task ~now:"2019-01-01")

let () =
  Alcotest.run "task_protocol"
    [
      ( "validation",
        [
          Alcotest.test_case "create_valid" `Quick test_create_valid;
          Alcotest.test_case "create_empty_title" `Quick test_create_empty_title;
          Alcotest.test_case "create_invalid_deadline" `Quick
            test_create_invalid_deadline;
        ] );
      ( "json",
        [ Alcotest.test_case "json_roundtrip" `Quick test_json_roundtrip ] );
      ("utils", [ Alcotest.test_case "is_overdue" `Quick test_is_overdue ]);
    ]
