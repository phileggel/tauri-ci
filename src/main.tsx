import { invoke } from "@tauri-apps/api/core";
import { StrictMode, useEffect, useState } from "react";
import { createRoot } from "react-dom/client";

function App() {
  const [count, setCount] = useState<number | null>(null);

  useEffect(() => {
    invoke<number>("note_count").then(setCount);
  }, []);

  return <p data-testid="count" style={{ background: "black", height: 200 }}>{count === null ? "…" : `${count} notes`}</p>;
}

createRoot(document.getElementById("root")!).render(
  <StrictMode>
    <App />
  </StrictMode>,
);
