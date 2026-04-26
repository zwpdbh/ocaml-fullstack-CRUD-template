open Lwt.Syntax

type tool = {
  name : string;
  description : string;
  input_schema : Yojson.Safe.t;
  handler : Yojson.Safe.t -> (Yojson.Safe.t, string) result Lwt.t;
}

type session = { id : string; push : string option -> unit }

type t = {
  tools : (string, tool) Hashtbl.t;
  sessions : (string, session) Hashtbl.t;
  mutable session_counter : int;
}

let create () =
  {
    tools = Hashtbl.create 16;
    sessions = Hashtbl.create 16;
    session_counter = 0;
  }

let add_tool t tool = Hashtbl.replace t.tools tool.name tool

let generate_session_id () =
  let ts = Unix.gettimeofday () in
  let rand = Random.int 1_000_000 in
  Printf.sprintf "sess_%014.0f_%06d" (ts *. 1_000_000.) rand

(* -------------------------------------------------------------------------- *)
(* JSON-RPC helpers                                                           *)
(* -------------------------------------------------------------------------- *)

let jsonrpc_ok id result =
  `Assoc
    [
      ("jsonrpc", `String "2.0");
      ("id", (id :> Yojson.Safe.t));
      ("result", result);
    ]

let jsonrpc_error id code message =
  `Assoc
    [
      ("jsonrpc", `String "2.0");
      ("id", (id :> Yojson.Safe.t));
      ("error", `Assoc [ ("code", `Int code); ("message", `String message) ]);
    ]

let parse_packet body =
  try
    let json = Yojson.Safe.from_string body in
    Some (Jsonrpc.Packet.t_of_yojson json)
  with _ -> None

(* -------------------------------------------------------------------------- *)
(* MCP protocol handlers                                                      *)
(* -------------------------------------------------------------------------- *)

let mcp_protocol_version = "2024-11-05"

let handle_initialize () =
  `Assoc
    [
      ("protocolVersion", `String mcp_protocol_version);
      ( "capabilities",
        `Assoc [ ("tools", `Assoc [ ("listChanged", `Bool false) ]) ] );
      ( "serverInfo",
        `Assoc [ ("name", `String "dream-mcp"); ("version", `String "0.1.0") ]
      );
    ]

let handle_tools_list t =
  let tools =
    Hashtbl.fold
      (fun _name tool acc ->
        `Assoc
          [
            ("name", `String tool.name);
            ("description", `String tool.description);
            ("inputSchema", tool.input_schema);
          ]
        :: acc)
      t.tools []
  in
  `Assoc [ ("tools", `List tools) ]

let run_tool t name args =
  match Hashtbl.find_opt t.tools name with
  | None -> Lwt.return_error (-32601, Printf.sprintf "Tool not found: %s" name)
  | Some tool -> (
      let* result = tool.handler args in
      match result with
      | Ok json ->
          Lwt.return_ok
            (`Assoc
               [
                 ( "content",
                   `List
                     [
                       `Assoc
                         [
                           ("type", `String "text");
                           ("text", `String (Yojson.Safe.to_string json));
                         ];
                     ] );
                 ("isError", `Bool false);
               ])
      | Error msg ->
          Lwt.return_ok
            (`Assoc
               [
                 ( "content",
                   `List
                     [
                       `Assoc
                         [ ("type", `String "text"); ("text", `String msg) ];
                     ] );
                 ("isError", `Bool true);
               ]))

let handle_tools_call t id params =
  match params with
  | Some (`Assoc props) -> (
      match List.assoc_opt "name" props with
      | Some (`String name) -> (
          let args =
            match List.assoc_opt "arguments" props with
            | Some args -> args
            | None -> `Assoc []
          in
          let* result = run_tool t name args in
          match result with
          | Ok json -> Lwt.return (jsonrpc_ok id json)
          | Error (code, msg) -> Lwt.return (jsonrpc_error id code msg))
      | _ ->
          Lwt.return
            (jsonrpc_error id (-32602) "Missing 'name' in tool call params"))
  | _ -> Lwt.return (jsonrpc_error id (-32602) "Invalid tool call params")

(* -------------------------------------------------------------------------- *)
(* Request dispatch                                                           *)
(* -------------------------------------------------------------------------- *)

let dispatch t (req : Jsonrpc.Request.t) : Yojson.Safe.t Lwt.t =
  match req.method_ with
  | "initialize" -> Lwt.return (jsonrpc_ok req.id (handle_initialize ()))
  | "tools/list" -> Lwt.return (jsonrpc_ok req.id (handle_tools_list t))
  | "tools/call" -> handle_tools_call t req.id req.params
  | _ ->
      Lwt.return
        (jsonrpc_error req.id (-32601)
           (Printf.sprintf "Method not found: %s" req.method_))

(* -------------------------------------------------------------------------- *)
(* HTTP handlers                                                              *)
(* -------------------------------------------------------------------------- *)

let sse_handler t _req =
  let session_id = generate_session_id () in
  let stream, push = Lwt_stream.create () in
  let session = { id = session_id; push } in
  Hashtbl.replace t.sessions session_id session;

  (* Send the endpoint event immediately *)
  push
    (Some
       (Printf.sprintf "event: endpoint\ndata: /messages?session_id=%s\n\n"
          session_id));

  Dream.stream (fun dream_stream ->
      let rec loop () =
        Lwt.catch
          (fun () ->
            let* msg = Lwt_stream.next stream in
            let* () = Dream.write dream_stream msg in
            let* () = Dream.flush dream_stream in
            loop ())
          (function
            | Lwt_stream.Empty -> Lwt.return_unit | _ -> Lwt.return_unit)
      in
      loop ())

let messages_handler t req =
  let* body = Dream.body req in
  match parse_packet body with
  | None -> Dream.respond ~status:`Bad_Request "Invalid JSON-RPC"
  | Some packet -> (
      match packet with
      | Jsonrpc.Packet.Notification n -> (
          match n.method_ with
          | "notifications/initialized" -> Dream.respond ~status:`Accepted ""
          | _ -> Dream.respond ~status:`Bad_Request "Unknown notification")
      | Jsonrpc.Packet.Request r ->
          let* response_json = dispatch t r in
          Dream.respond ~status:`OK (Yojson.Safe.to_string response_json)
      | _ -> Dream.respond ~status:`Bad_Request "Unsupported packet type")

let routes t =
  [
    Dream.get "/sse" (sse_handler t);
    Dream.post "/messages" (messages_handler t);
  ]
