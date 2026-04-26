type workflow = {
  id: string,
  name: string,
  status: string,
};

let mock_workflows = [|
  {
    id: "wf_1",
    name: "Customer Support Bot",
    status: "active",
  },
  {
    id: "wf_2",
    name: "Code Review Pipeline",
    status: "draft",
  },
  {
    id: "wf_3",
    name: "Data Ingestion Flow",
    status: "archived",
  },
|];

[@react.component]
let make = () => {
  <div className="workflow-list">
    <h1> {React.string("Workflows")} </h1>
    <ul>
      {Belt.Array.map(mock_workflows, w =>
         <li key={w.id}>
           <a
             href={"#/workflows/" ++ w.id}
             onClick={_ => Router.navigate("/workflows/" ++ w.id)}>
             {React.string(w.name)}
           </a>
           <span className="status">
             {React.string(" [" ++ w.status ++ "]")}
           </span>
         </li>
       )
       |> React.array}
    </ul>
  </div>;
};
