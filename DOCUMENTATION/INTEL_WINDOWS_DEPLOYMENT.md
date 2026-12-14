# Intel-Powered Windows PC Deployment Guide (OpenVINO + Godot)

> **Current validation status:** The installed V2 Windows game passed its automated chapter and retry tests on Intel Core i5-10210U on December 15, 2026. Historical tests are separately identified below.


## Play the Windows release

The standalone installer includes the game, Python and OpenVINO runtime. Once release assets are published, obtain the installer or final submission ZIP from the repository Releases page. No separate Godot or Python installation is needed for playing. For manual installation, follow the Explain folder in the submission ZIP. Keep the GAME, AI and runtime directories together.

## Reproduce source-mode inference on Intel Windows

Install Godot 4.7.2, Python 3.12.10 x64, Git and Git LFS, and current drivers on an Intel-powered Windows PC. Run these commands from the cloned repository:

```powershell
git lfs install
git lfs pull
py -3.12 -m venv .venv
& .\.venv\Scripts\python.exe -m pip install -r requirements.txt
& .\.venv\Scripts\python.exe .\GAME_Chapter1_Story\tools\chapter_basin_ai.py --device CPU --output .\basin_test.json
```

Open GAME_Chapter1_Story/project.godot in Godot and allow asset import. The current release entry scene is res://scenes/street.tscn. Keep the adjacent AI and .venv directories available in source mode.

Use standard ONNX tensor operators or OpenVINO IR. Verify CPU inference first; evaluate GPU and NPU independently on supported Intel hardware. Do not report unmeasured device performance.






