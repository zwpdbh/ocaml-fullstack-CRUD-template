# Dream MCP — Guide for Adding Tools

Read this when working with the `dream-mcp` library or adding MCP tools to the server.

## Architecture

```
Kimi CLI → MCP endpoint (/mcp/sse) → Dream_mcp → JSON-RPC handler → Tool execution
```

The `dream-mcp` library provides:
- SSE endpoint (`/sse`) for streaming
- Message endpoint (`/messages`) for JSON-RPC
- Protocol version: `2024-11-05`
- Supports: `initialize`, `tools/list`, `tools/call`

## Adding a New MCP Tool

### 1. Define the tool in `main.ml`

Add to `setup_mcp ()` before `mcp` is returned:

```ocaml
Dream_mcp.add_tool mcp
  {
    name = "my_tool_name";
    description = "What this tool does";
    input_schema =
      `Assoc
        [
          ("type", `String "object");
          ( "properties",
            `Assoc
              [
                ( "param_name",
                  `Assoc
                    [
                      ("type", `String "string");
                      ("description", `String "What this param is for");
                    ] );
              ] );
        ];
    handler =
      (fun params ->
        let value =
          match params with
          | `Assoc props -> (
              match List.assoc_opt "param_name" props with
              | Some (`String s) -> s
              | _ -> "default")
          | _ -> "default"
        in
        let* result = do_something value in
        Lwt.return_ok (`Assoc [("result", `String result)]));
  };
```

### 2. Handler Pattern

Handlers receive `Yojson.Safe.t` and return `(Yojson.Safe.t, string) result Lwt.t`:

```ocaml
handler : Yojson.Safe.t -> (Yojson.Safe.t, string) result Lwt.t
```

- **Success:** `Lwt.return_ok json_value`
- **Error:** `Lwt.return_error "human-readable error message"`

### 3. Common Handler Patterns

**Extract optional integer param:**
```ocaml
let limit =
  match params with
  | `Assoc props -> (
      match List.assoc_opt "limit" props with
      | Some (`Int n) -> n
      | _ -> 50)
  | _ -> 50
```

**Extract required string param:**
```ocaml
let workflow_id =
  match params with
  | `Assoc props -> (
      match List.assoc_opt "workflow_id" props with
      | Some (`String s) -> s
      | _ -> return_error "workflow_id is required")
  | _ -> return_error "invalid params"
```

**Return a list:**
```ocaml
Lwt.return_ok
  (`List
     [
       `Assoc [("id", `String "1"); ("name", `String "Alice")];
       `Assoc [("id", `String "2"); ("name", `String "Bob")];
     ])
```

### 4. Wire It Up

MCP routes are conditionally mounted in `main.ml`:

```ocaml
let mcp_routes =
  if Sys.getenv_opt "ENABLE_MCP" = Some "1" then
    Dream.scope "/mcp" [] (Dream_mcp.routes (setup_mcp ()))
  else Dream.scope "/mcp" [] []
```

Start the server with MCP:
```bash
ENABLE_MCP=1 make dev
```

## Testing Tools

Test manually with curl:

```bash
# Initialize
curl -X POST http://localhost:8000/mcp/messages \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"test","version":"1.0"}}}'

# List tools
curl -X POST http://localhost:8000/mcp/messages \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","id":2,"method":"tools/list"}'

# Call a tool
curl -X POST http://localhost:8000/mcp/messages \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"get_server_events","arguments":{"limit":10}}}'
```

## Available Tools (Current)

| Tool | Description | Params |
|------|-------------|--------|
| `get_server_events` | Retrieve recent telemetry events | `limit` (int, optional, default 50) |
| `get_health_status` | Check server health and event counts | none |

## Telemetry Integration

When adding domain tools, emit telemetry so they're observable:

```ocaml
Octopus_core.Telemetry.info ~source:"my_feature"
  ~data:[("tool", "my_tool_name"); ("param", value)]
  "Tool invoked"
```
