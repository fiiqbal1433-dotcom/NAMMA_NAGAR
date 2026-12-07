# Automated ChatGPT ↔ GitHub ↔ Antigravity Communication Bridge

## Architecture

1. **ChatGPT** creates tasks (issues/comments) and commits source code/scripts to `fiiqbal1433-dotcom/NAMMA_NAGAR` on GitHub.
2. **Antigravity Native Scheduled Automation (`NAMMA NAGAR GitHub Bridge`)** polls GitHub on a cron schedule (`CRON_TZ=Asia/Kolkata */15 * * * *`) once enabled by the user in the **Automations** dashboard (`[Open Automations Dashboard](sidecar://dashboard)`).
3. Each run executes `C:\NAMMA_NAGAR\AUTOMATION\github_bridge_poll.ps1` -> `C:\NAMMA_NAGAR\AUTOMATION\github_bridge.py`.
4. Approved tasks use an explicit directive in an issue body or comment authored by the repository owner (`fiiqbal1433-dotcom`):
   ```text
   ANTIGRAVITY_TASK: <allowlisted_action>
   ```
   Optional JSON parameters on the same line:
   ```text
   ANTIGRAVITY_TASK: run_blender_script ARGS: {"script": "ART/scripts/my_prop.py"}
   ```
5. Antigravity executes locally, saves results, posts a sanitized `<!-- antigravity-bridge-report -->` comment back to the originating GitHub issue, and records the processed `(source_id, sha256)` key in `AUTOMATION/logs/bridge_state.json`.
6. ChatGPT reads the GitHub comment, reviews errors/logs, pushes corrections (`git_sync_ff` + `run_pytest`), and posts a new task comment.

## Allowlisted Actions (No Arbitrary Shell Execution)

| Action | Behavior |
| --- | --- |
| `bridge_ping` | Runs `TESTS/test_studio_integration.py` quietly |
| `run_pytest` | Runs full `TESTS/` suite (`pytest -v`) |
| `run_openvino_cpu` | Runs OpenVINO CPU ONNX benchmark (`ai_inference_test.py`) |
| `verify_godot_cli` | Checks `godot --headless --version` |
| `verify_blender_cli` | Checks `blender --background --version` |
| `run_blender_script` | Runs a `.py` file strictly inside `ART/scripts/` or `TESTS/` via `run_chatgpt_blender_script.ps1` |
| `git_sync_ff` | Runs `git pull --ff-only origin main` only if working tree is completely clean |

## Built-In Safeguards

- **Trusted Author Only:** Ignores tasks not authored by `fiiqbal1433-dotcom`.
- **No Arbitrary Shell Commands:** Only the 7 allowlisted actions above can run.
- **Duplicate & Infinite-Loop Prevention:** `bridge_state.json` records every executed/failed/rejected `(source_id, payload_hash)`, skips comments containing `<!-- antigravity-bridge-report -->`, and caps tasks per run (`--max-tasks 2`).
- **Conflict & Lock Protection:** Acquires `AUTOMATION/locks/github_bridge.lock` and aborts if another studio lock is active; `git_sync_ff` refuses dirty working trees.
- **Zero Credit / Security Guard:** Never triggers Tripo/Meshy paid generation or exposes tokens; `sanitize_output` redacts Bearer/`gh*`/`sk-*`/`msy_*` tokens before commenting.
