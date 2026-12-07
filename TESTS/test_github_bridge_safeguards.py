import sys
from pathlib import Path

sys.path.insert(0, r"C:\NAMMA_NAGAR\AUTOMATION")
import github_bridge  # noqa: E402


def test_allowlist_blocks_arbitrary_commands():
    ok, msg = github_bridge.execute_allowlisted_action("rm_rf_everything", {})
    assert not ok
    assert "not in ALLOWLISTED_ACTIONS" in msg


def test_blender_script_path_traversal_blocked():
    ok, msg = github_bridge.execute_allowlisted_action(
        "run_blender_script", {"script": "../../Windows/System32/evil.py"}
    )
    assert not ok
    assert "Rejected script outside ART/scripts or TESTS" in msg


def test_sanitize_output_redacts_tokens():
    raw = "Authorization: Bearer secretToken123 gho_abcdef12345 sk-ant-xyz999 msy_token555"
    cleaned = github_bridge.sanitize_output(raw)
    assert "secretToken123" not in cleaned
    assert "abcdef12345" not in cleaned
    assert "xyz999" not in cleaned
    assert "token555" not in cleaned
    assert "[REDACTED]" in cleaned
