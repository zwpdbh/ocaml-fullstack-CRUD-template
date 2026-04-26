[@react.component]
let make = () => {
  let (route, set_route) = React.useState(() => Router.parse());

  React.useEffect0(() => {
    let handle_hash_change = _ => set_route(_ => Router.parse());
    Webapi.Dom.Window.addEventListener(
      "hashchange",
      handle_hash_change,
      Webapi.Dom.window,
    );
    Some(
      () =>
        Webapi.Dom.Window.removeEventListener(
          "hashchange",
          handle_hash_change,
          Webapi.Dom.window,
        ),
    );
  });

  let page =
    switch (route) {
    | Home => <Home />
    | Workflows => <WorkflowList />
    | WorkflowEditor(id) => <WorkflowEditor workflow_id=id />
    | Chat(id) => <ChatView workflow_id=id />
    | NotFound => <p> {React.string("Page not found")} </p>
    };

  <Layout> page </Layout>;
};
