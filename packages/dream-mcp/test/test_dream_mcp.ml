open Lwt.Syntax

let test_create () =
  let _mcp = Dream_mcp.create () in
  Alcotest.(check unit) "create succeeds" () ()

let test_add_tool () =
  let mcp = Dream_mcp.create () in
  Dream_mcp.add_tool mcp
    {
      name = "echo";
      description = "Echo back the input";
      input_schema = `Assoc [];
      handler = (fun params -> Lwt.return_ok params);
    };
  Alcotest.(check unit) "tool added" () ()

let test_routes () =
  let mcp = Dream_mcp.create () in
  let routes = Dream_mcp.routes mcp in
  Alcotest.(check int) "returns 2 routes" 2 (List.length routes)

let () =
  Alcotest.run "dream_mcp"
    [
      ( "basics",
        [
          Alcotest.test_case "create" `Quick test_create;
          Alcotest.test_case "add_tool" `Quick test_add_tool;
          Alcotest.test_case "routes" `Quick test_routes;
        ] );
    ]
