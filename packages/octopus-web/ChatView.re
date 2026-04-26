[@react.component]
let make = (~workflow_id) => {
  <div className="chat-view">
    <h1> {React.string("Chat")} </h1>
    <p> {React.string("Workflow ID: " ++ workflow_id)} </p>
    <p>
      {React.string(
         "(Real-time chat placeholder — WebSocket integration coming soon)",
       )}
    </p>
  </div>;
};
