[@react.component]
let make = (~workflow_id) => {
  <div className="workflow-editor">
    <h1> {React.string("Workflow Editor")} </h1>
    <p> {React.string("Workflow ID: " ++ workflow_id)} </p>
    <p>
      {React.string(
         "(Graph editor placeholder — React Flow integration coming soon)",
       )}
    </p>
  </div>;
};
