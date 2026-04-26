[@react.component]
let make = (~children) => {
  <div className="layout">
    <nav className="sidebar">
      <h2> {React.string("Octopus")} </h2>
      <ul>
        <li>
          <a href="#/" onClick={_ => Router.navigate("/")}>
            {React.string("Home")}
          </a>
        </li>
        <li>
          <a href="#/workflows" onClick={_ => Router.navigate("/workflows")}>
            {React.string("Workflows")}
          </a>
        </li>
      </ul>
    </nav>
    <main className="content"> children </main>
  </div>;
};
