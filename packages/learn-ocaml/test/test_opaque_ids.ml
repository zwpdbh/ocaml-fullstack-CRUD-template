(* Tests for Exercise 02: Opaque IDs *)

open Learn_ocaml.Opaque_ids

let test_ids_are_not_interchangeable () =
  let uid = User_id.wrap "user_1" in
  let tid = Task_id.wrap "task_1" in
  (* These compile because they are the same module type: *)
  Alcotest.(check bool) "user equal" true (User_id.equal uid uid);
  Alcotest.(check bool) "task equal" true (Task_id.equal tid tid);
  (* The type system prevents this at compile time:
     User_id.equal uid tid  <-- ERROR!
  *)
  ()

let test_roundtrip () =
  let uid = User_id.wrap "alice" in
  Alcotest.(check string) "unwrap roundtrip" "alice" (User_id.unwrap uid)

let test_compare () =
  let a = User_id.wrap "alice" in
  let b = User_id.wrap "bob" in
  Alcotest.(check int) "alice < bob" (-1) (User_id.compare a b)

let test_show () =
  let uid = User_id.wrap "u_42" in
  Alcotest.(check string) "show" "u_42" (User_id.show uid)

let () =
  Alcotest.run "opaque_ids"
    [
      ( "basics",
        [
          Alcotest.test_case "ids_not_interchangeable" `Quick
            test_ids_are_not_interchangeable;
          Alcotest.test_case "roundtrip" `Quick test_roundtrip;
          Alcotest.test_case "compare" `Quick test_compare;
          Alcotest.test_case "show" `Quick test_show;
        ] );
    ]
