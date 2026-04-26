(** Workflow graph domain model.

    A workflow is a project's org chart — an aggregate root composed of [node]s
    (roles) and [edge]s (relationships between roles). Tasks flow along edges
    from one role to another.

    Domain invariants:
    - Only [Draft] workflows may be modified.
    - Edges must reference nodes that exist within the same workflow.
    - No self-loops (an edge from a node to itself).
    - No duplicate directed edges between the same ordered pair of nodes.
    - A workflow must have at least one node to be activated.
    - A workflow must be connected (as an undirected graph) to be activated. *)

(** {1 Identifiers} *)

module Workflow_id = Id.Workflow
module Node_id = Id.Node
module Edge_id = Id.Edge

(** {1 Value Objects} *)

type workflow_status = Draft | Active

type position = { x : float; y : float }
(** Visual position of a node on the canvas. *)

(** {1 Entities} *)

type node = {
  id : Node_id.t;
  workflow_id : Workflow_id.t;
  role_name : string;
  skills : string list;
  position : position;
}
(** A role in the workflow graph. Exactly one occupant (human or AI) fills a
    role at any given time. *)

type edge = {
  id : Edge_id.t;
  workflow_id : Workflow_id.t;
  from_node : Node_id.t;
  to_node : Node_id.t;
  label : string option;
}
(** A directed relationship between two roles. Tasks flow [from_node] →
    [to_node]. *)

type workflow = {
  id : Workflow_id.t;
  name : string;
  description : string option;
  status : workflow_status;
  nodes : node list;
  edges : edge list;
}
(** The aggregate root. Encapsulates a collection of nodes and edges that form a
    project's org chart. *)

(** {1 Aggregate Factory} *)

val create :
  id:Workflow_id.t -> name:string -> ?description:string -> unit -> workflow
(** Create a new workflow in [Draft] status with no nodes or edges.

    The caller is responsible for generating a unique [id] (typically via the
    application or infrastructure layer). *)

(** {1 Mutations} *)

val add_node :
  workflow ->
  id:Node_id.t ->
  role_name:string ->
  ?skills:string list ->
  ?position:position ->
  unit ->
  (node * workflow, string) Result.t
(** Add a node to a [Draft] workflow.

    Fails if the workflow is not [Draft] or if a node with the same [id] already
    exists. *)

val add_edge :
  workflow ->
  id:Edge_id.t ->
  from_node:Node_id.t ->
  to_node:Node_id.t ->
  ?label:string ->
  unit ->
  (edge * workflow, string) Result.t
(** Add a directed edge to a [Draft] workflow.

    Fails if:
    - the workflow is not [Draft];
    - [from_node] equals [to_node] (self-loop);
    - either endpoint does not exist in the workflow;
    - a directed edge already exists between the same ordered pair. *)

val remove_node : workflow -> Node_id.t -> (workflow, string) Result.t
(** Remove a node and all incident edges from a [Draft] workflow.

    Fails if the workflow is not [Draft] or the node does not exist. *)

val remove_edge : workflow -> Edge_id.t -> (workflow, string) Result.t
(** Remove an edge from a [Draft] workflow.

    Fails if the workflow is not [Draft] or the edge does not exist. *)

val activate : workflow -> (workflow, string) Result.t
(** Activate a [Draft] workflow.

    Validates that the workflow has at least one node and that the graph is
    connected (as an undirected graph). Returns an error if validation fails. *)

val deactivate : workflow -> (workflow, string) Result.t
(** Deactivate an [Active] workflow, returning it to [Draft].

    Fails if the workflow is not [Active]. Useful when no tasks are in flight
    and the graph needs editing. *)

(** {1 Queries} *)

val find_node : workflow -> Node_id.t -> node option
val find_edge : workflow -> Edge_id.t -> edge option

val node_edges : workflow -> Node_id.t -> edge list
(** All edges incident to a node — both incoming and outgoing. *)

val has_node : workflow -> Node_id.t -> bool
val has_edge : workflow -> Edge_id.t -> bool

(** {1 Validation} *)

val validate : workflow -> (unit, string list) Result.t
(** Check all structural invariants, collecting every violation.

    Checks: no self-loops, all edge endpoints exist, no duplicate directed
    edges. Does {i not} check connectivity or minimum node count — those are
    [activate]-time concerns. *)

(** {1 Serialization helpers} *)

val encode_status : workflow_status -> string
(** [encode_status s] returns the database representation of [s]. *)

val decode_status : string -> (workflow_status, string) Result.t
(** [decode_status s] parses a database status string into the domain type. *)

(** {1 JSON serialization} *)

(* Generated automatically by [@@deriving yojson] on each type. *)

val workflow_to_yojson : workflow -> Yojson.Safe.t
val workflow_of_yojson : Yojson.Safe.t -> (workflow, string) Result.t

val node_to_yojson : node -> Yojson.Safe.t
val node_of_yojson : Yojson.Safe.t -> (node, string) Result.t

val edge_to_yojson : edge -> Yojson.Safe.t
val edge_of_yojson : Yojson.Safe.t -> (edge, string) Result.t
