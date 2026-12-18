# RURU MCP Stdio Server (`ruru-mcp-server`)

`cmd/ruru-mcp-server` exposes a running RURU instance over the Model Context Protocol (MCP) JSON-RPC 2.0 stdio transport so external MCP clients and IDEs can inspect tasks, coverage, findings, egress posture, and reports, or start tasks and finding retests via RURU's authenticated HTTP API.

## Build

```bash
go build -trimpath -o ruru-mcp-server ./cmd/ruru-mcp-server
```

## Configuration

| Environment variable | Required | Description |
| --- | --- | --- |
| `RURU_URL` | Yes | Base `http://` or `https://` URL of the RURU server (for example `http://127.0.0.1:8787`). Credentials embedded in the URL are rejected. |
| `RURU_TOKEN` | Recommended | Operator Bearer JWT sent in `Authorization: Bearer <token>`. Never logged or echoed in errors. |

## Security Boundaries

- **No approval bypass**: target-gate and command-intercept approvals remain human-only in the RURU Web UI and are intentionally not exposed as MCP tools.
- **No redirect following**: HTTP redirects are refused so Bearer tokens cannot leak to another origin.
- **Strict ID validation**: `task_id` and `finding_id` must be positive integers before constructing API paths.
- **Bounded payloads**: JSON-RPC input lines are capped at 1 MiB and HTTP responses at 512 KiB.

## Available Tools

- Read-only: `ruru_health`, `ruru_list_tasks`, `ruru_get_task`, `ruru_list_findings`, `ruru_get_task_coverage`, `ruru_get_task_frontier`, `ruru_get_task_egress`, `ruru_get_task_report`
- Operator actions: `ruru_create_task`, `ruru_start_finding_retest`
