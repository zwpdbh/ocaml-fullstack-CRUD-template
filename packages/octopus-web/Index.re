let root =
  switch (Webapi.Dom.Document.getElementById("root", Webapi.Dom.document)) {
  | Some(el) => el
  | None => failwith("Root element not found")
  };

let () = {
  let reactRoot = ReactDOM.Client.createRoot(root);
  let app = <App />;
  ReactDOM.Client.render(reactRoot, app);
};
