# Meshy-to-Blender-to-Godot Asset Pipeline

## 1. Official Meshy MCP Research Summary

- **Official Repository:** `meshy-dev/meshy-mcp-server` (MIT License).
- **Connection Modes:**
  1. **Hosted Streamable HTTP MCP:** `https://mcp.meshy.ai/mcp` (OAuth browser sign-in flow; no raw API key pasted into config files).
  2. **Local MCP Server:** Uses a Meshy API key (`MESHY_API_KEY`) supplied via environment variable / Bearer auth.
- **Credit & Cost Controls:**
  - Text-to-3D, Image-to-3D, re-texturing, rigging, and animation actions consume **Meshy platform credits** billed to the authenticated Meshy account tier.
  - The server exposes a balance-check tool (`get_balance`) to inspect remaining credits before triggering generation tasks.
  - **Studio Rule:** Never purchase subscriptions or trigger credit-consuming Meshy API calls without explicit user approval.

## 2. Asset Pipeline Architecture

```text
[1. Meshy AI (Manual Web UI or Approved MCP)]
      │  Export high-poly / textured mesh (.glb / .fbx)
      ▼
[2. C:\NAMMA_NAGAR\ART\meshy_raw\]
      │  Blender 4.5.10 LTS background script (AUTOMATION/)
      │  - Normalize scale (1 Blender unit = 1 meter, +Y forward / Godot +Y up)
      │  - Apply transforms, clean loose geometry, verify PBR Principled BSDF
      │  - Optional LOD / decimation & origin-to-bottom placement
      ▼
[3. C:\NAMMA_NAGAR\ASSETS\<asset_name>.glb]
      │  AUTOMATION/godot_import_and_validate.ps1
      │  - Copy into GAME/assets/
      │  - Run `godot --headless --import` + SceneTree MeshInstance3D validation
      ▼
[4. C:\NAMMA_NAGAR\GAME\ (Godot 4.7.2 Scene)]
      │  AUTOMATION/godot_build_windows.ps1
      ▼
[5. C:\NAMMA_NAGAR\BUILDS\<build>.exe]
```

## 3. Manual / Optional MCP Enablement

To connect Meshy later (only after user sign-in and approval):
1. Authenticate at `https://www.meshy.ai/` and verify available free/paid credits.
2. Either configure the hosted MCP URL (`https://mcp.meshy.ai/mcp`) in Claude Code (`claude mcp add --transport http meshy https://mcp.meshy.ai/mcp`) for OAuth login, or export raw `.glb` assets manually from the Meshy web app into `ART\meshy_raw\` with zero MCP setup required.
