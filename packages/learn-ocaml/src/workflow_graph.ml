(* Exercise 04: Graph Structure and Routing

   TODO: Implement the workflow graph using association lists or Map.

   Key OCaml concepts to practice:
   - The Map module (Map.Make with String keys)
   - List processing (map, filter, fold_left, mem)
   - Recursive functions with accumulator (visited set)
   - Algorithm implementation (Kahn's topological sort)

   HINT: Start with a simple representation:
   - Nodes: Map from name -> node
   - Edges: Map from name -> neighbor name list
*)

type node = { name : string; skills : string list }

type t = {
  nodes : (string, node) Hashtbl.t;
  edges : (string, string list) Hashtbl.t;
}

let empty = { nodes = Hashtbl.create 16; edges = Hashtbl.create 16 }

let add_node graph node =
  ignore (graph, node);
  failwith "TODO: implement add_node"

let add_edge graph ~from ~to_ =
  ignore (graph, from, to_);
  failwith "TODO: implement add_edge"

let nodes graph =
  ignore graph;
  failwith "TODO: implement nodes"

let edges graph =
  ignore graph;
  failwith "TODO: implement edges"

let downstream graph ~node =
  ignore (graph, node);
  failwith "TODO: implement downstream"

let can_reach graph ~from ~to_ =
  ignore (graph, from, to_);
  failwith "TODO: implement can_reach"

let topological_order graph =
  ignore graph;
  failwith "TODO: implement topological_order"
