# C4 context: EngHarness for PLE

Who and what the harness talks to, as decided in
[ADR-001](../adr/001-cloud-models-and-two-machine-setup.md). Planned ("to-be") view.

```mermaid
C4Context
  title EngHarness: system context (to-be, 2026-12-18)

  Person(graham, "Graham", "Builds the harness on camera; approves tests, merges PRs")

  System(harness, "EngHarness", "Python WebSocket server: planner, worker and verifier roles, plus a typed maths engine")

  System_Ext(evaluator, "PLE evaluator", "Kaggle/PLE task runner: sends tasks over WebSocket, grades the deliverables")
  System_Ext(taskenv, "Task container", "Per-task files and MCP servers (documents, spreadsheets, email, CAD); no network")
  System_Ext(vertex, "Vertex AI: model ladder", "gemma-4-26b, gemini-3.8-flash, gemini-4-argon (submission); via the kit model proxy (local) or the competition gateway (scored runs)")
  System_Ext(github, "GitHub", "Public repo, CI, and the submitted commit with artifacts/")

  Rel(evaluator, harness, "Starts tasks, receives done", "WebSocket")
  Rel(harness, taskenv, "Runs commands, reads/writes files, calls MCP", "taskbridge protocol")
  Rel(harness, vertex, "Chat completions with tool calls", "HTTPS via egress proxy")
  Rel(graham, github, "Pushes code, reviews PRs")
  Rel(github, evaluator, "Entry: harness + artifacts/")
```

## Where it runs

```mermaid
flowchart LR
  subgraph mac["Mac Mini (ARM, 16 GB)"]
    dev["Code, tests, kit check, light smoke runs"]
    proxyM["kit model proxy :4000"]
  end
  subgraph vm["GCP x86 VM (~8 vCPU / 32 GB, on demand)"]
    runs["eval/run.py: full dev + holdout runs"]
    proxyV["kit model proxy :4000"]
  end
  vertex[("Vertex AI, project engharness-ple\ngemma-4-26b / gemini-3.8-flash /\ngemini-4-argon (submission)")]
  subgraph pi["Raspberry Pi (one-off demo)"]
    tiny["small local model\nkit smoke task only"]
  end
  dev --> proxyM --> vertex
  runs --> proxyV --> vertex
  dev -. "kit check --model-base-url" .-> tiny
```
