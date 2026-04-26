open Octopus_core

type db_uri = string

val find_by_id :
  db_uri -> Workflow_graph.Workflow_id.t -> (Workflow_graph.workflow, string) Result.t Lwt.t
(** Fetch a workflow aggregate (with nodes and edges) by ID. *)

val insert :
  db_uri -> Workflow_graph.workflow -> (unit, string) Result.t Lwt.t
(** Persist a complete workflow aggregate inside a database transaction. *)
