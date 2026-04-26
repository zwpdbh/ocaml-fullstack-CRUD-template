type route =
  | Home
  | Workflows
  | WorkflowEditor(string)
  | Chat(string)
  | NotFound;

let parse = () => {
  let hash =
    Webapi.Dom.Window.location(Webapi.Dom.window) |> Webapi.Dom.Location.hash;
  switch (hash) {
  | ""
  | "#"
  | "#/" => Home
  | "#/workflows" => Workflows
  | _ when Js.String.startsWith(~prefix="#/workflows/", hash) =>
    let id = String.sub(hash, 14, String.length(hash) - 14);
    WorkflowEditor(id);
  | _ when Js.String.startsWith(~prefix="#/chat/", hash) =>
    let id = String.sub(hash, 7, String.length(hash) - 7);
    Chat(id);
  | _ => NotFound
  };
};

let navigate = (path: string) => {
  let loc = Webapi.Dom.Window.location(Webapi.Dom.window);
  Webapi.Dom.Location.setHash(loc, path);
};
