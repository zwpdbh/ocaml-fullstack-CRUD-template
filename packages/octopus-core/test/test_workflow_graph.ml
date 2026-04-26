open Octopus_core
module WG = Workflow_graph
module Wf_id = WG.Workflow_id
module Node_id = WG.Node_id
module Edge_id = WG.Edge_id

let check_ok msg = function
  | Ok v -> v
  | Error e -> Alcotest.fail (msg ^ ": " ^ e)

let check_err msg = function
  | Ok _ -> Alcotest.fail (msg ^ ": expected error")
  | Error e -> e

let wf_a = Wf_id.wrap "wf-a"
let n_dev = Node_id.wrap "n-dev"
let n_review = Node_id.wrap "n-review"
let n_deploy = Node_id.wrap "n-deploy"
let e1 = Edge_id.wrap "e1"
let e2 = Edge_id.wrap "e2"
let e3 = Edge_id.wrap "e3"

let sample_workflow () =
  let wf =
    WG.create ~id:wf_a ~name:"CI Pipeline" ~description:"Build and deploy" ()
  in
  let _, wf =
    check_ok "add dev" (WG.add_node wf ~id:n_dev ~role_name:"Developer" ())
  in
  let _, wf =
    check_ok "add review" (WG.add_node wf ~id:n_review ~role_name:"Reviewer" ())
  in
  let _, wf =
    check_ok "add deploy" (WG.add_node wf ~id:n_deploy ~role_name:"Deployer" ())
  in
  let _, wf =
    check_ok "add e1"
      (WG.add_edge wf ~id:e1 ~from_node:n_dev ~to_node:n_review ())
  in
  let _, wf =
    check_ok "add e2"
      (WG.add_edge wf ~id:e2 ~from_node:n_review ~to_node:n_deploy ())
  in
  wf

let test_create () =
  let wf = WG.create ~id:wf_a ~name:"Test" () in
  Alcotest.(check string) "name" "Test" wf.name;
  Alcotest.(check (option string)) "description" None wf.description;
  Alcotest.(check int) "no nodes" 0 (List.length wf.nodes);
  Alcotest.(check int) "no edges" 0 (List.length wf.edges)

let test_add_node () =
  let wf = WG.create ~id:wf_a ~name:"Test" () in
  let node, wf =
    check_ok "add"
      (WG.add_node wf ~id:n_dev ~role_name:"Dev" ~skills:[ "ocaml"; "sql" ] ())
  in
  Alcotest.(check string) "role_name" "Dev" node.role_name;
  Alcotest.(check int) "skills count" 2 (List.length node.skills);
  Alcotest.(check int) "wf has 1 node" 1 (List.length wf.nodes);
  (* Duplicate ID fails. *)
  let err =
    check_err "duplicate" (WG.add_node wf ~id:n_dev ~role_name:"Other" ())
  in
  Alcotest.(check string)
    "duplicate error" "Node with this ID already exists in workflow" err;
  (* Active workflow rejects additions. *)
  let wf = sample_workflow () in
  let wf = check_ok "activate" (WG.activate wf) in
  let err =
    check_err "active add"
      (WG.add_node wf ~id:(Node_id.wrap "x") ~role_name:"X" ())
  in
  Alcotest.(check string) "active error" "Cannot modify an active workflow" err

let test_add_edge () =
  let wf = sample_workflow () in
  (* Self-loop fails. *)
  let err =
    check_err "self-loop"
      (WG.add_edge wf ~id:e3 ~from_node:n_dev ~to_node:n_dev ())
  in
  Alcotest.(check string) "self-loop error" "Self-loops are not allowed" err;
  (* Missing source node fails. *)
  let err =
    check_err "missing source"
      (WG.add_edge wf ~id:e3 ~from_node:(Node_id.wrap "ghost") ~to_node:n_dev ())
  in
  Alcotest.(check string)
    "missing source error" "Source node does not exist in workflow" err;
  (* Duplicate edge fails. *)
  let err =
    check_err "duplicate edge"
      (WG.add_edge wf ~id:e3 ~from_node:n_dev ~to_node:n_review ())
  in
  Alcotest.(check string)
    "duplicate edge error" "A directed edge already exists between these nodes"
    err;
  (* Reverse edge is allowed. *)
  let _, wf =
    check_ok "reverse edge"
      (WG.add_edge wf ~id:e3 ~from_node:n_review ~to_node:n_dev ())
  in
  Alcotest.(check int) "4 edges" 3 (List.length wf.edges)

let test_remove_node () =
  let wf = sample_workflow () in
  let wf = check_ok "remove review" (WG.remove_node wf n_review) in
  Alcotest.(check int) "2 nodes left" 2 (List.length wf.nodes);
  Alcotest.(check int) "0 edges left" 0 (List.length wf.edges);
  (* Remove non-existent fails. *)
  let err = check_err "missing" (WG.remove_node wf (Node_id.wrap "ghost")) in
  Alcotest.(check string) "missing error" "Node not found in workflow" err

let test_remove_edge () =
  let wf = sample_workflow () in
  let wf = check_ok "remove e1" (WG.remove_edge wf e1) in
  Alcotest.(check int) "1 edge left" 1 (List.length wf.edges);
  let err = check_err "missing" (WG.remove_edge wf (Edge_id.wrap "ghost")) in
  Alcotest.(check string) "missing error" "Edge not found in workflow" err

let test_activate () =
  (* Empty workflow fails. *)
  let wf = WG.create ~id:wf_a ~name:"Empty" () in
  let err = check_err "empty" (WG.activate wf) in
  Alcotest.(check string)
    "empty error" "Workflow must have at least one node to be activated" err;
  (* Disconnected graph fails. *)
  let wf = WG.create ~id:wf_a ~name:"Disconnected" () in
  let _, wf = check_ok "add a" (WG.add_node wf ~id:n_dev ~role_name:"A" ()) in
  let _, wf =
    check_ok "add b" (WG.add_node wf ~id:n_review ~role_name:"B" ())
  in
  let err = check_err "disconnected" (WG.activate wf) in
  Alcotest.(check string)
    "disconnected error" "Workflow graph must be connected" err;
  (* Connected graph succeeds. *)
  let wf = sample_workflow () in
  let wf = check_ok "activate" (WG.activate wf) in
  Alcotest.(check bool) "is active" true (wf.status = Active);
  (* Idempotent. *)
  let wf = check_ok "re-activate" (WG.activate wf) in
  Alcotest.(check bool) "still active" true (wf.status = Active)

let test_deactivate () =
  let wf = sample_workflow () in
  let wf = check_ok "activate" (WG.activate wf) in
  let wf = check_ok "deactivate" (WG.deactivate wf) in
  Alcotest.(check bool) "draft again" true (wf.status = Draft);
  (* Can re-activate after deactivate. *)
  let wf = check_ok "re-activate" (WG.activate wf) in
  Alcotest.(check bool) "active again" true (wf.status = Active);
  (* Cannot deactivate a draft workflow. *)
  let wf = WG.create ~id:wf_a ~name:"Draft" () in
  let err = check_err "deactivate draft" (WG.deactivate wf) in
  Alcotest.(check string) "draft error" "Cannot deactivate a draft workflow" err

let test_queries () =
  let wf = sample_workflow () in
  Alcotest.(check bool) "has dev" true (WG.has_node wf n_dev);
  Alcotest.(check bool) "no ghost" false (WG.has_node wf (Node_id.wrap "ghost"));
  Alcotest.(check bool) "has e1" true (WG.has_edge wf e1);
  let n = Option.get (WG.find_node wf n_dev) in
  Alcotest.(check string) "found dev" "Developer" n.role_name;
  let edges = WG.node_edges wf n_review in
  Alcotest.(check int) "review has 2 edges" 2 (List.length edges)

let test_validate () =
  let wf = sample_workflow () in
  (match WG.validate wf with
  | Ok () -> ()
  | Error errs ->
      Alcotest.fail ("valid workflow failed: " ^ String.concat ", " errs));
  (* Manually construct an invalid workflow to test validation. *)
  let bad_wf =
    {
      wf with
      edges =
        {
          id = e3;
          workflow_id = wf_a;
          from_node = n_dev;
          to_node = n_dev;
          label = None;
        }
        :: wf.edges;
    }
  in
  match WG.validate bad_wf with
  | Ok () -> Alcotest.fail "expected validation error for self-loop"
  | Error errs ->
      Alcotest.(check int) "1 error" 1 (List.length errs);
      Alcotest.(check string)
        "self-loop msg" "Self-loops are not allowed" (List.hd errs)

let () =
  Alcotest.run "workflow_graph"
    [
      ( "basics",
        [
          Alcotest.test_case "create" `Quick test_create;
          Alcotest.test_case "add_node" `Quick test_add_node;
          Alcotest.test_case "add_edge" `Quick test_add_edge;
          Alcotest.test_case "remove_node" `Quick test_remove_node;
          Alcotest.test_case "remove_edge" `Quick test_remove_edge;
          Alcotest.test_case "activate" `Quick test_activate;
          Alcotest.test_case "deactivate" `Quick test_deactivate;
          Alcotest.test_case "queries" `Quick test_queries;
          Alcotest.test_case "validate" `Quick test_validate;
        ] );
    ]
