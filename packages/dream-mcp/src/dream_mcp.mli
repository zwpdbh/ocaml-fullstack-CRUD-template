(** Dream MCP — Model Context Protocol server for Dream applications.

    Mounts SSE-over-HTTP endpoints into a Dream router so LLM agents can
    discover and invoke tools exposed by your application.

    Usage:
    {[
      let mcp = Dream_mcp.create () in
      Dream_mcp.add_tool mcp { name = "hello"; ... };
      Dream.router [
        Dream.scope "/mcp" [] (Dream_mcp.routes mcp);
        ...
      ]
    ]} *)

type tool = {
  name : string;
  description : string;
  input_schema : Yojson.Safe.t;
      (** JSON Schema object describing the tool's input parameters. *)
  handler : Yojson.Safe.t -> (Yojson.Safe.t, string) result Lwt.t;
      (** Handler receives the parsed [params] JSON object and must return
          either [Ok result_json] or [Error message]. *)
}

type t

val create : unit -> t
(** Create a new MCP server instance. *)

val add_tool : t -> tool -> unit
(** Register a tool. Overwrites any existing tool with the same name. *)

val routes : t -> Dream.route list
(** Dream routes for the MCP SSE endpoint and message handler.

    Mount at a path of your choice, typically [Dream.scope "/mcp" []]:
    {[
      Dream.scope "/mcp" [] (Dream_mcp.routes mcp)
    ]} *)
