open Lwt.Syntax
open Octopus_core
module Wg = Workflow_graph

type db_uri = string

let ( let** ) x f =
  let* r = x in
  match r with
  | Ok v -> f v
  | Error e -> Lwt.return_error (Caqti_error.show e)

let ( let*? ) x f =
  let* r = x in
  match r with
  | Ok v -> f v
  | Error e -> Lwt.return_error e

let encode_skills skills =
  `List (List.map (fun s -> `String s) skills)
  |> Yojson.Safe.to_string

let decode_skills s =
  match Yojson.Safe.from_string s with
  | `List items ->
      List.filter_map (function `String str -> Some str | _ -> None) items
  | _ -> []

let with_connection db_uri f =
  let* result = Caqti_lwt_unix.connect (Uri.of_string db_uri) in
  match result with
  | Error e -> Lwt.return_error (Caqti_error.show e)
  | Ok conn ->
      let (module Conn : Caqti_lwt.CONNECTION) = conn in
      let* r = f (module Conn : Caqti_lwt.CONNECTION) in
      let* () = Conn.disconnect () in
      Lwt.return r

let find_by_id db_uri workflow_id =
  with_connection db_uri (fun (module Conn : Caqti_lwt.CONNECTION) ->
    let id_str = Wg.Workflow_id.unwrap workflow_id in
    let** row_opt = Conn.find_opt Workflow_queries.workflow_by_id id_str in
    match row_opt with
    | None -> Lwt.return_error "workflow not found"
    | Some (id, name, desc, status_str) ->
        let** nodes_rows =
          Conn.collect_list Workflow_queries.nodes_by_workflow_id id_str
        in
        let** edges_rows =
          Conn.collect_list Workflow_queries.edges_by_workflow_id id_str
        in
        match Wg.decode_status status_str with
        | Error e -> Lwt.return_error e
        | Ok status ->
            let nodes =
              List.map
                (fun (id, wf_id, role, skills_json, x, y) ->
                  { Wg.id = Wg.Node_id.wrap id
                  ; workflow_id = Wg.Workflow_id.wrap wf_id
                  ; role_name = role
                  ; skills = decode_skills skills_json
                  ; position = { x; y }
                  })
                nodes_rows
            in
            let edges =
              List.map
                (fun (id, wf_id, from_id, to_id, label) ->
                  { Wg.id = Wg.Edge_id.wrap id
                  ; workflow_id = Wg.Workflow_id.wrap wf_id
                  ; from_node = Wg.Node_id.wrap from_id
                  ; to_node = Wg.Node_id.wrap to_id
                  ; label
                  })
                edges_rows
            in
            Lwt.return_ok
              { Wg.id = Wg.Workflow_id.wrap id
              ; name
              ; description = desc
              ; status
              ; nodes
              ; edges
              })

let insert_nodes (module Conn : Caqti_lwt.CONNECTION) nodes wf_id =
  let rec loop = function
    | [] -> Lwt.return_ok ()
    | (node : Wg.node) :: rest ->
        let** () =
          Conn.exec Workflow_queries.insert_node
            ( Wg.Node_id.unwrap node.id
            , wf_id
            , node.role_name
            , encode_skills node.skills
            , node.position.x
            , node.position.y )
        in
        loop rest
  in
  loop nodes

let insert_edges (module Conn : Caqti_lwt.CONNECTION) edges wf_id =
  let rec loop = function
    | [] -> Lwt.return_ok ()
    | (edge : Wg.edge) :: rest ->
        let** () =
          Conn.exec Workflow_queries.insert_edge
            ( Wg.Edge_id.unwrap edge.id
            , wf_id
            , Wg.Node_id.unwrap edge.from_node
            , Wg.Node_id.unwrap edge.to_node
            , edge.label )
        in
        loop rest
  in
  loop edges

let insert db_uri (workflow : Wg.workflow) =
  with_connection db_uri (fun (module Conn : Caqti_lwt.CONNECTION) ->
    let* start_result = Conn.start () in
    match start_result with
    | Error e -> Lwt.return_error (Caqti_error.show e)
    | Ok () ->
        let* inner =
          let** () =
            Conn.exec Workflow_queries.insert_workflow
              ( Wg.Workflow_id.unwrap workflow.id
              , workflow.name
              , workflow.description
              , Wg.encode_status workflow.status )
          in
          let*? () =
            insert_nodes (module Conn) workflow.nodes
              (Wg.Workflow_id.unwrap workflow.id)
          in
          let*? () =
            insert_edges (module Conn) workflow.edges
              (Wg.Workflow_id.unwrap workflow.id)
          in
          Lwt.return_ok ()
        in
        (match inner with
        | Ok () ->
            let* commit_result = Conn.commit () in
            (match commit_result with
            | Ok () -> Lwt.return_ok ()
            | Error e -> Lwt.return_error (Caqti_error.show e))
        | Error e ->
            let* _ = Conn.rollback () in
            Lwt.return_error e))
