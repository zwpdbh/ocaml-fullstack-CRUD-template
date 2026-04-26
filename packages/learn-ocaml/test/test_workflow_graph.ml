(* Tests for Exercise 04: Workflow Graph *)

open Learn_ocaml.Workflow_graph

let ( let* ) r f = match r with Ok x -> f x | Error e -> Alcotest.fail e

let sample_graph () =
  let g = empty in
  let g = add_node g { name = "PM"; skills = [ "product" ] } in
  let g = add_node g { name = "TL"; skills = [ "architecture" ] } in
  let g = add_node g { name = "Dev"; skills = [ "coding" ] } in
  let g = add_node g { name = "QA"; skills = [ "testing" ] } in
  let* g = add_edge g ~from:"PM" ~to_:"TL" in
  let* g = add_edge g ~from:"TL" ~to_:"Dev" in
  let* g = add_edge g ~from:"TL" ~to_:"QA" in
  let* g = add_edge g ~from:"Dev" ~to_:"QA" in
  g

let test_nodes () =
  let g = sample_graph () in
  Alcotest.(check int) "4 nodes" 4 (List.length (nodes g))

let test_edges () =
  let g = sample_graph () in
  Alcotest.(check int) "4 edges" 4 (List.length (edges g))

let test_downstream () =
  let g = sample_graph () in
  let tl_down = downstream g ~node:"TL" in
  Alcotest.(check int) "TL has 2 downstream" 2 (List.length tl_down)

let test_can_reach () =
  let g = sample_graph () in
  Alcotest.(check bool)
    "PM can reach QA" true
    (can_reach g ~from:"PM" ~to_:"QA");
  Alcotest.(check bool)
    "QA cannot reach PM" false
    (can_reach g ~from:"QA" ~to_:"PM")

let test_topological_order () =
  let g = sample_graph () in
  match topological_order g with
  | Ok order ->
      Alcotest.(check bool)
        "PM before TL" true
        (List.find_index (fun x -> x = "PM") order
        < List.find_index (fun x -> x = "TL") order)
  | Error e -> Alcotest.fail ("topo sort: " ^ e)

let test_cycle_detection () =
  let g = empty in
  let g = add_node g { name = "A"; skills = [] } in
  let g = add_node g { name = "B"; skills = [] } in
  match
    let* g = add_edge g ~from:"A" ~to_:"B" in
    add_edge g ~from:"B" ~to_:"A"
  with
  | Ok g -> (
      match topological_order g with
      | Ok _ -> Alcotest.fail "cycle should be detected"
      | Error _ -> ())
  | Error e -> Alcotest.fail ("edge add: " ^ e)

let () =
  Alcotest.run "workflow_graph"
    [
      ( "basics",
        [
          Alcotest.test_case "nodes" `Quick test_nodes;
          Alcotest.test_case "edges" `Quick test_edges;
          Alcotest.test_case "downstream" `Quick test_downstream;
          Alcotest.test_case "can_reach" `Quick test_can_reach;
          Alcotest.test_case "topological_order" `Quick test_topological_order;
          Alcotest.test_case "cycle_detection" `Quick test_cycle_detection;
        ] );
    ]
