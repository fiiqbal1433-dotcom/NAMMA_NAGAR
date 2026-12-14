# NAMMA NAGAR — Historical Tool Connection & Verification Report

> **Current release validation (December 15, 2026):** Windows Chapter 1 V2 was built on an Intel Core i5-10210U / Intel UHD laptop. The team reported successful installation, and the installed executable passed the automated headless Balanced-plan chapter and second-storm retry (exit code 0). OpenVINO CPU inference: 0.2107 ms; synthetic held-out MAE: 0.865 cm; simulated peak-depth reduction: 76.07% (108.42 cm to 25.94 cm). Intel UHD automatic Low graphics startup was separately verified. Rendered playtesting, other plans on the installed build, clean-machine installation and GPU/NPU inference require separate validation. Earlier non-Intel development is historical; competition eligibility remains subject to organizer confirmation. See [README.md](README.md).

- **Project:** NAMMA NAGAR
- **Team:** BAD COMPANY
- **Competition:** Intel Game for Good 2026
- **Date:** 2026-12-07
- **Workspace:** `C:\NAMMA_NAGAR`

---

## 1. Tool Connection Status Matrix

| Tool / Integration | Status | Connection / Version | Verification Result | Remaining Auth / Notes |
| --- | --- | --- | --- | --- |
| **ChatGPT** | **ROLE ACTIVE** | Lead programmer, architect, creative designer, AI engineer | Collaborates via GitHub (`fiiqbal1433-dotcom/NAMMA_NAGAR`), code/ZIPs (`IMPORTS/`), and Blender `.py` scripts (`ART/scripts/`) | Never uses subscription as API key |
| **Antigravity** | **CONNECTED** | Antigravity Desktop App (local execution & automation agent) | Executed all local builds, tests, and native Scheduled Automation creation | Enable `NAMMA NAGAR GitHub Bridge` in dashboard only when ready |
| **GitHub (`gh` + Git)** | **CONNECTED** | `gh 2.106.0`, Git `2.56.1.windows.1`, private `fiiqbal1433-dotcom/NAMMA_NAGAR` | `gh auth setup-git`; push & pull (`exit 0`); bridge round-trip tested on Issue #2 (`bridge_ping` + duplicate skip) | None (`fiiqbal1433-dotcom` keyring active) |
| **Tripo AI (MCP)** | **CONNECTED & VERIFIED** | Plugin `tripo-studio-mcp` (`0.1.8`) + workspace skill `.agents/skills/tripo-studio-mcp` (`npx skills add`); `tripo` (`https://msapi.tripo3d.ai/mcp`) in `~/.gemini/config/mcp_config.json` | OAuth 2.1 + PKCE sign-in complete; **39 Tripo MCP tools** loaded; `tripo_list_model_assets(page_size=2)` -> `{"models":[]}`, `tripo_list_model_tasks(page_size=2)` -> `{"tasks":[]}` (`0` credits spent) | No live credit balance tool exposed by Tripo MCP (reference rules in `credit-rules.md`); generation/spending remains disabled unless approved |
| **Blender (`4.5.10 LTS`)** | **CONNECTED** | Background Python CLI (`Python 3.11.11`, `bpy 4.5.10 LTS`) | Procedural `bmesh` + UVs + packed PNG + PBR + `BLENDER_EEVEE_NEXT` render + GLB export verified (`exit 0`) | Third-party Blender MCP skipped |
| **Mixamo** | **PIPELINE READY** | Character animation source -> Blender optimization -> Godot GLB | Handled via Blender `4.5.10 LTS` FBX/GLB normalization pipeline | User web sign-in when fetching animations |
| **Godot (`4.7.2.stable`)** | **CONNECTED** | Headless CLI + `4.7.2.stable` Windows export templates | GLB import, `SceneTree` validation, Vulkan `1.4.357` Forward+ render, Windows EXE export (`109,127,680` bytes) | Third-party Godot MCP skipped |
| **OpenVINO (`2026.5.0`)** | **CONNECTED (CPU Baseline)** | `CPU` (`AMD Ryzen 7 7445HS`) ONNX Runtime | `test_nav_mlp.onnx` (`1,895` bytes, opset 17): `mean 0.0344–0.0621 ms` (`exit 0`) | Intel validation was pending at the time; see subsequent release validation above |
| **VS Code (`1.149.0`)** | **CONNECTED** | `ms-python.python@2026.10.0`, `ms-python.vscode-pylance@2026.4.1`, `geequlim.godot-tools@2.7.1` | `.vscode/settings.json` & `.vscode/extensions.json` configured; `code C:\NAMMA_NAGAR` opened (`exit 0`) | Signed in with GitHub (`fiiqbal1433-dotcom`) |
| **Meshy (Optional)** | **STANDBY** | `meshy` plugin (`disabled: true`) + `AUTOMATION/meshy_ingest_and_prepare.py` | Endpoint & pipeline verified; preserved untouched | Skipped unless explicitly approved |
| **Claude Code / Higgsfield** | **SKIPPED** | `claude 2.1.334` installed locally; Higgsfield not installed | Skipped per project directive | Deferred |

---

## 2. Verified Automation Bridge vs Manual Actions

### Verified Automated Behavior
1. **GitHub Task Polling & Execution (`AUTOMATION/github_bridge.py` + `github_bridge_poll.ps1`):**
   - Verified on disposable Issue #2 (`[BRIDGE_TEST] Harmless Bridge Verification Ping` with `ANTIGRAVITY_TASK: bridge_ping`):
     - Poll 1 (`POLL1_EXIT: 0`) fetched Issue #2 directly via `gh`, executed `pytest` (`2 passed in 2.31s`), and posted `<!-- antigravity-bridge-report -->` back onto Issue #2.
     - Poll 2 (`POLL2_EXIT: 0`) skipped Issue #2 (`skipped_duplicate`), proving deduplication & infinite-loop protection.
     - Safeguard unit tests (`TESTS/test_github_bridge_safeguards.py`) verify allowlist rejection, path-traversal blocking, and token redaction.
2. **Native Antigravity Scheduled Automation (`NAMMA NAGAR GitHub Bridge`):**
   - Created in Antigravity (`CRON_TZ=Asia/Kolkata */15 * * * *`, workspace `file:///C:/NAMMA_NAGAR`, least-privilege command/file grants, **disabled by default**).

### Historical studio administration checklist (not needed to play V2)
1. **Enabling Scheduled Polling:** By Antigravity security policy, the agent cannot auto-enable scheduled automations; user enables **`NAMMA NAGAR GitHub Bridge`** in the **Automations** dashboard (`sidecar://dashboard`) when ready for unattended 15-minute polling.
2. **Competition Eligibility & Intel PC Validation:** Subsequent Intel testing is recorded above; earlier Ryzen development eligibility remains subject to organizer clarification.
