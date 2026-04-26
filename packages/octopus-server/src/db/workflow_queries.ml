open Caqti_request.Infix

let workflow_by_id =
  Caqti_type.(string ->! t4 string string (option string) string)
    {| SELECT id, name, description, status FROM workflows WHERE id = ? |}

let nodes_by_workflow_id =
  Caqti_type.(string ->* t6 string string string string float float)
    {| SELECT id, workflow_id, role_name, skills, position_x, position_y
       FROM nodes WHERE workflow_id = ? |}

let edges_by_workflow_id =
  Caqti_type.(string ->* t5 string string string string (option string))
    {| SELECT id, workflow_id, from_node_id, to_node_id, label
       FROM edges WHERE workflow_id = ? |}

let insert_workflow =
  Caqti_type.(t4 string string (option string) string ->. unit)
    {| INSERT INTO workflows (id, name, description, status)
       VALUES (?, ?, ?, ?) |}

let insert_node =
  Caqti_type.(t6 string string string string float float ->. unit)
    {| INSERT INTO nodes (id, workflow_id, role_name, skills, position_x, position_y)
       VALUES (?, ?, ?, ?, ?, ?) |}

let insert_edge =
  Caqti_type.(t5 string string string string (option string) ->. unit)
    {| INSERT INTO edges (id, workflow_id, from_node_id, to_node_id, label)
       VALUES (?, ?, ?, ?, ?) |}

let delete_nodes_by_workflow =
  Caqti_type.(string ->. unit) {| DELETE FROM nodes WHERE workflow_id = ? |}

let delete_edges_by_workflow =
  Caqti_type.(string ->. unit) {| DELETE FROM edges WHERE workflow_id = ? |}
