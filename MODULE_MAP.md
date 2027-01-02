# Module map

| Path | Role |
| --- | --- |
| main.tg | arguments, data folder, server loop |
| app/core/hub.tg | agents, messages, claims, tasks, saving |
| app/core/mcp.tg | JSON-RPC and the MCP tools |
| app/core/http.tg | request parsing, responses, access rules |
| app/core/server.tg | sockets loop, held calls, web API |
| app/core/jsonw.tg | JSON writing |
| app/features/web_page.tg | dashboard page |
| app/features/office_page.tg | office view of the dashboard, served as /office.js |
| app/platform/<os>/netsys.tg | sockets, files, environment (one per OS, chosen with --path) |

Dependency: tigr_json v0.4.5 (decoder), used by app/core/hub.tg, mcp.tg and server.tg.
