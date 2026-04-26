open Lwt.Syntax
open Octopus_core
module Repo = Db.Workflow_repo
module Wg = Workflow_graph

let db_uri = "postgresql://postgres:postgres@localhost:5433/octopus_ocaml_dev"

let sample_workflow () =
  let unique = Printf.sprintf "%f" (Unix.gettimeofday ()) in
  let wf_id = Wg.Workflow_id.wrap ("repo-wf-" ^ unique) in
  let n1 = Wg.Node_id.wrap ("repo-n1-" ^ unique) in
  let n2 = Wg.Node_id.wrap ("repo-n2-" ^ unique) in
  let e1 = Wg.Edge_id.wrap ("repo-e1-" ^ unique) in
  let wf =
    Wg.create ~id:wf_id ~name:"Repo Test" ~description:"Testing roundtrip" ()
  in
  let _, wf =
    match
      Wg.add_node wf ~id:n1 ~role_name:"Developer" ~skills:[ "ocaml"; "sql" ]
        ~position:{ x = 10.0; y = 20.0 } ()
    with
    | Ok r -> r
    | Error e -> Alcotest.fail ("add_node: " ^ e)
  in
  let _, wf =
    match
      Wg.add_node wf ~id:n2 ~role_name:"Reviewer" ~skills:[ "review" ]
        ~position:{ x = 30.0; y = 40.0 } ()
    with
    | Ok r -> r
    | Error e -> Alcotest.fail ("add_node: " ^ e)
  in
  let _, wf =
    match
      Wg.add_edge wf ~id:e1 ~from_node:n1 ~to_node:n2 ~label:"reviews" ()
    with
    | Ok r -> r
    | Error e -> Alcotest.fail ("add_edge: " ^ e)
  in
  wf

let test_roundtrip () =
  Lwt_main.run
    (let original = sample_workflow () in
     let* insert_result = Repo.insert db_uri original in
     (match insert_result with
     | Error e -> Alcotest.fail ("insert failed: " ^ e)
     | Ok () -> ());
     let* find_result = Repo.find_by_id db_uri original.id in
     match find_result with
     | Error e -> Alcotest.fail ("find_by_id failed: " ^ e)
     | Ok loaded ->
         Alcotest.(check string) "name" original.name loaded.name;
         Alcotest.(check (option string))
           "description" original.description loaded.description;
         Alcotest.(check int)
           "node count"
           (List.length original.nodes)
           (List.length loaded.nodes);
         Alcotest.(check int)
           "edge count"
           (List.length original.edges)
           (List.length loaded.edges);
         Lwt.return_unit)

let () =
  Alcotest.run "workflow_repo"
    [
      ( "roundtrip",
        [ Alcotest.test_case "insert and find" `Quick test_roundtrip ] );
    ]
