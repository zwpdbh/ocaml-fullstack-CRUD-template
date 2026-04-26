module Workflow_id = Id.Workflow
module Node_id = Id.Node
module Edge_id = Id.Edge

type workflow_status = Draft | Active [@@deriving yojson]
type position = { x : float; y : float } [@@deriving yojson]

type node = {
  id : Node_id.t;
  workflow_id : Workflow_id.t;
  role_name : string;
  skills : string list;
  position : position;
} [@@deriving yojson]

type edge = {
  id : Edge_id.t;
  workflow_id : Workflow_id.t;
  from_node : Node_id.t;
  to_node : Node_id.t;
  label : string option;
} [@@deriving yojson]

type workflow = {
  id : Workflow_id.t;
  name : string;
  description : string option;
  status : workflow_status;
  nodes : node list;
  edges : edge list;
} [@@deriving yojson]

(* --------------------------------------------------------------------------- *)
(* Helpers *)
(* --------------------------------------------------------------------------- *)

let ensure_draft wf =
  match wf.status with
  | Draft -> Ok ()
  | Active -> Error "Cannot modify an active workflow"

(* --------------------------------------------------------------------------- *)
(* Factory *)
(* --------------------------------------------------------------------------- *)

let create ~id ~name ?description () =
  { id; name; description; status = Draft; nodes = []; edges = [] }

(* --------------------------------------------------------------------------- *)
(* Mutations *)
(* --------------------------------------------------------------------------- *)

let add_node (wf : workflow) ~(id : Node_id.t) ~role_name ?(skills = [])
    ?(position = { x = 0.0; y = 0.0 }) () =
  match ensure_draft wf with
  | Error _ as e -> e
  | Ok () ->
      if List.exists (fun (n : node) -> Node_id.equal n.id id) wf.nodes then
        Error "Node with this ID already exists in workflow"
      else
        let node = { id; workflow_id = wf.id; role_name; skills; position } in
        Ok (node, { wf with nodes = node :: wf.nodes })

let add_edge (wf : workflow) ~(id : Edge_id.t) ~from_node ~to_node ?label () =
  match ensure_draft wf with
  | Error _ as e -> e
  | Ok () ->
      if Node_id.equal from_node to_node then Error "Self-loops are not allowed"
      else if
        not
          (List.exists
             (fun (n : node) -> Node_id.equal n.id from_node)
             wf.nodes)
      then Error "Source node does not exist in workflow"
      else if
        not
          (List.exists (fun (n : node) -> Node_id.equal n.id to_node) wf.nodes)
      then Error "Target node does not exist in workflow"
      else if
        List.exists
          (fun (e : edge) ->
            Node_id.equal e.from_node from_node
            && Node_id.equal e.to_node to_node)
          wf.edges
      then Error "A directed edge already exists between these nodes"
      else
        let edge = { id; workflow_id = wf.id; from_node; to_node; label } in
        Ok (edge, { wf with edges = edge :: wf.edges })

let remove_node (wf : workflow) (node_id : Node_id.t) =
  match ensure_draft wf with
  | Error _ as e -> e
  | Ok () ->
      let remaining_nodes =
        List.filter
          (fun (n : node) -> not (Node_id.equal n.id node_id))
          wf.nodes
      in
      if List.length remaining_nodes = List.length wf.nodes then
        Error "Node not found in workflow"
      else
        let remaining_edges =
          List.filter
            (fun (e : edge) ->
              not
                (Node_id.equal e.from_node node_id
                || Node_id.equal e.to_node node_id))
            wf.edges
        in
        Ok { wf with nodes = remaining_nodes; edges = remaining_edges }

let remove_edge (wf : workflow) (edge_id : Edge_id.t) =
  match ensure_draft wf with
  | Error _ as e -> e
  | Ok () ->
      let remaining_edges =
        List.filter
          (fun (e : edge) -> not (Edge_id.equal e.id edge_id))
          wf.edges
      in
      if List.length remaining_edges = List.length wf.edges then
        Error "Edge not found in workflow"
      else Ok { wf with edges = remaining_edges }

(* --------------------------------------------------------------------------- *)
(* Lifecycle transitions *)
(* --------------------------------------------------------------------------- *)

let activate (wf : workflow) =
  match wf.status with
  | Active -> Ok wf
  | Draft ->
      if wf.nodes = [] then
        Error "Workflow must have at least one node to be activated"
      else
        (* Undirected BFS to check connectivity. *)
        let rec bfs visited = function
          | [] -> visited
          | h :: t ->
              if List.exists (Node_id.equal h) visited then bfs visited t
              else
                let neighbors =
                  List.filter_map
                    (fun (e : edge) ->
                      if Node_id.equal e.from_node h then Some e.to_node
                      else if Node_id.equal e.to_node h then Some e.from_node
                      else None)
                    wf.edges
                in
                bfs (h :: visited) (t @ neighbors)
        in
        let start = (List.hd wf.nodes).id in
        let visited = bfs [] [ start ] in
        if List.length visited = List.length wf.nodes then
          Ok { wf with status = Active }
        else Error "Workflow graph must be connected"

let deactivate (wf : workflow) =
  match wf.status with
  | Active -> Ok { wf with status = Draft }
  | Draft -> Error "Cannot deactivate a draft workflow"

(* --------------------------------------------------------------------------- *)
(* Queries *)
(* --------------------------------------------------------------------------- *)

let find_node (wf : workflow) (id : Node_id.t) =
  List.find_opt (fun (n : node) -> Node_id.equal n.id id) wf.nodes

let find_edge (wf : workflow) (id : Edge_id.t) =
  List.find_opt (fun (e : edge) -> Edge_id.equal e.id id) wf.edges

let node_edges (wf : workflow) (node_id : Node_id.t) =
  List.filter
    (fun (e : edge) ->
      Node_id.equal e.from_node node_id || Node_id.equal e.to_node node_id)
    wf.edges

let has_node (wf : workflow) (id : Node_id.t) =
  List.exists (fun (n : node) -> Node_id.equal n.id id) wf.nodes

let has_edge (wf : workflow) (id : Edge_id.t) =
  List.exists (fun (e : edge) -> Edge_id.equal e.id id) wf.edges

(* --------------------------------------------------------------------------- *)
(* Validation *)
(* --------------------------------------------------------------------------- *)

let validate (wf : workflow) =
  let errs = ref [] in
  let add_err msg = errs := msg :: !errs in

  (* Self-loops. *)
  List.iter
    (fun (e : edge) ->
      if Node_id.equal e.from_node e.to_node then
        add_err "Self-loops are not allowed")
    wf.edges;

  (* Edge endpoint existence. *)
  List.iter
    (fun (e : edge) ->
      if not (has_node wf e.from_node) then
        add_err "Edge references a non-existent source node";
      if not (has_node wf e.to_node) then
        add_err "Edge references a non-existent target node")
    wf.edges;

  (* Duplicate directed edges. *)
  let rec find_dups seen = function
    | [] -> ()
    | e :: rest ->
        let pair = (e.from_node, e.to_node) in
        if
          List.exists
            (fun (f, t) ->
              Node_id.equal f (fst pair) && Node_id.equal t (snd pair))
            seen
        then add_err "Duplicate directed edge between the same nodes";
        find_dups (pair :: seen) rest
  in
  find_dups [] wf.edges;

  match List.rev !errs with [] -> Ok () | errs -> Error errs

(* --------------------------------------------------------------------------- *)
(* Serialization helpers                                                       *)
(* --------------------------------------------------------------------------- *)

let encode_status = function Draft -> "draft" | Active -> "active"

let decode_status = function
  | "draft" -> Ok Draft
  | "active" -> Ok Active
  | s -> Error ("invalid workflow_status: " ^ s)
