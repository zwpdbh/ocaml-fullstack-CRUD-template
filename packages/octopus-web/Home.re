[@react.component]
let make = () => {
  <div className="home">
    <h1> {React.string("Welcome to Octopus")} </h1>
    <p>
      {React.string(
         "A compile-time-correctness-first multi-agent workflow orchestrator.",
       )}
    </p>
    <button onClick={_ => Router.navigate("/workflows")}>
      {React.string("Browse Workflows")}
    </button>
  </div>;
};
