open Octopus_core

let test_roundtrip_message () =
  let msg : Protocol_t.message =
    {
      id = Id.Message.wrap "msg_1";
      workflow_id = Id.Workflow.wrap "wf_1";
      node_id = Id.Node.wrap "node_a";
      source_node_id = Id.Node.wrap "node_b";
      content = "hello world";
      parent_message_id = None;
      conversation_id = None;
      client_ref = Some "ref_42";
      inserted_at = "2024-01-01T00:00:00Z";
    }
  in
  let json = Protocol_j.string_of_message msg in
  let msg' = Protocol_j.message_of_string json in
  Alcotest.(check string) "content roundtrip" msg.content msg'.content;
  Alcotest.(check bool) "id roundtrip" (Id.Message.equal msg.id msg'.id) true;
  Alcotest.(check (option string))
    "client_ref roundtrip" msg.client_ref msg'.client_ref

let test_roundtrip_client_event () =
  let event : Protocol_t.client_event =
    `AgentTyping
      { node_id = Id.Node.wrap "node_1"; workflow_id = Id.Workflow.wrap "wf_1" }
  in
  let json = Protocol_j.string_of_client_event event in
  let event' = Protocol_j.client_event_of_string json in
  match event' with
  | `AgentTyping t ->
      Alcotest.(check bool)
        "node_id roundtrip"
        (Id.Node.equal (Id.Node.wrap "node_1") t.node_id)
        true
  | _ -> Alcotest.fail "expected AgentTyping"

let test_roundtrip_workflow () =
  let wf : Protocol_t.workflow =
    {
      id = Id.Workflow.wrap "wf_1";
      name = "Test Workflow";
      description = Some "A test workflow";
      status = `Active;
      settings = None;
    }
  in
  let json = Protocol_j.string_of_workflow wf in
  let wf' = Protocol_j.workflow_of_string json in
  Alcotest.(check string) "workflow name roundtrip" wf.name wf'.name;
  Alcotest.(check (option string))
    "description roundtrip" wf.description wf'.description

let test_roundtrip_server_event () =
  let event : Protocol_t.server_event = `ForceDisconnect `TokenExpired in
  let json = Protocol_j.string_of_server_event event in
  let event' = Protocol_j.server_event_of_string json in
  match event' with
  | `ForceDisconnect `TokenExpired -> ()
  | _ -> Alcotest.fail "expected ForceDisconnect TokenExpired"

let () =
  Alcotest.run "protocol"
    [
      ( "roundtrip",
        [
          Alcotest.test_case "message" `Quick test_roundtrip_message;
          Alcotest.test_case "client_event" `Quick test_roundtrip_client_event;
          Alcotest.test_case "workflow" `Quick test_roundtrip_workflow;
          Alcotest.test_case "server_event" `Quick test_roundtrip_server_event;
        ] );
    ]
