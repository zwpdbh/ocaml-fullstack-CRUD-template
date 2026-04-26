open Lwt.Syntax

let setup_mcp telemetry () =
  let mcp = Dream_mcp.create () in
  Dream_mcp.add_tool mcp
    {
      name = "get_server_events";
      description = "Retrieve recent telemetry events from the Octopus server";
      input_schema =
        `Assoc
          [
            ("type", `String "object");
            ( "properties",
              `Assoc
                [
                  ( "limit",
                    `Assoc
                      [
                        ("type", `String "integer");
                        ( "description",
                          `String
                            "Maximum number of events to return (default 50)" );
                      ] );
                ] );
          ];
      handler =
        (fun params ->
          let limit =
            match params with
            | `Assoc props -> (
                match List.assoc_opt "limit" props with
                | Some (`Int n) -> n
                | _ -> 50)
            | _ -> 50
          in
          let* events = Octopus_core.Telemetry.recent telemetry ~limit () in
          Lwt.return_ok (Octopus_core.Telemetry.events_to_json events));
    };
  Dream_mcp.add_tool mcp
    {
      name = "get_health_status";
      description = "Check server health, uptime, and event counts";
      input_schema = `Assoc [];
      handler =
        (fun _ ->
          let* events_recorded = Octopus_core.Telemetry.count telemetry in
          let health =
            `Assoc
              [
                ("status", `String "ok");
                ("events_recorded", `Int events_recorded);
                ("timestamp", `Float (Unix.gettimeofday ()));
              ]
          in
          Lwt.return_ok health);
    };
  mcp

let run () =
  let telemetry = Octopus_core.Telemetry.create ~max_events:2000 () in
  Lwt.async (fun () ->
      Octopus_core.Telemetry.info telemetry ~source:"server"
        ~data:[ ("port", "8000") ]
        "Starting Octopus server");

  let mcp_routes =
    if Sys.getenv_opt "ENABLE_MCP" = Some "1" then
      Dream.scope "/mcp" [] (Dream_mcp.routes (setup_mcp telemetry ()))
    else Dream.scope "/mcp" [] []
  in

  Dream.run ~port:8000 @@ Dream.logger @@ Middleware.trace telemetry
  @@ Dream.router
       (mcp_routes
        :: [
             Dream.get "/health" (fun _ ->
                 let* () =
                   Octopus_core.Telemetry.info telemetry ~source:"health"
                     "Health check requested"
                 in
                 Dream.respond "OK");
             Dream.get "/api/workflows/:id" (fun req ->
                 let db_uri =
                   Option.value (Sys.getenv_opt "DATABASE_URL")
                     ~default:"postgresql://postgres:postgres@localhost:5433/octopus_ocaml_dev"
                 in
                 let id = Dream.param req "id" in
                 let* () =
                   Octopus_core.Telemetry.info telemetry ~source:"workflow_api"
                     ~data:[("id", id)]
                     "Fetching workflow by ID"
                 in
                 let* result =
                   Db.Workflow_repo.find_by_id db_uri
                     (Octopus_core.Workflow_graph.Workflow_id.wrap id)
                 in
                 match result with
                 | Error e ->
                     let* () =
                       Octopus_core.Telemetry.info telemetry ~source:"workflow_api"
                         ~data:[("id", id); ("error", e)]
                         "Workflow not found"
                     in
                     Dream.respond ~status:`Not_Found ("Workflow not found: " ^ e)
                 | Ok workflow ->
                     let json =
                       Octopus_core.Workflow_graph.workflow_to_yojson workflow
                     in
                     Dream.json (Yojson.Safe.to_string json));
             Dream.get "/api/workflows" (fun _ ->
                 let* () =
                   Octopus_core.Telemetry.info telemetry ~source:"workflow_api"
                     "Listing workflows"
                 in
                 let workflows =
                   `List
                     [
                       `Assoc
                         [
                           ("id", `String "wf_1");
                           ("name", `String "Customer Support Bot");
                           ("status", `String "active");
                         ];
                       `Assoc
                         [
                           ("id", `String "wf_2");
                           ("name", `String "Code Review Pipeline");
                           ("status", `String "draft");
                         ];
                       `Assoc
                         [
                           ("id", `String "wf_3");
                           ("name", `String "Data Ingestion Flow");
                           ("status", `String "archived");
                         ];
                     ]
                 in
                 Dream.json (Yojson.Safe.to_string workflows));
           ]
       @ Introspect.routes telemetry)

let () = run ()
