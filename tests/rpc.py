"""Exercise the IPC boundary without a lamp or a user's schedules."""
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

engine = Path(sys.argv[1]).resolve()
with tempfile.TemporaryDirectory() as tmp:
    env = dict(os.environ, HUE_GO_DATA_DIR=tmp)
    def call(command, payload):
        return subprocess.run([engine, command], input=json.dumps(payload).encode(),
                              capture_output=True, env=env, timeout=15, check=False)
    empty = call("--rpc", {"op":"device"})
    assert empty.returncode == 0 and json.loads(empty.stdout) is None
    missing = call("--rpc", {"op":"status"})
    assert missing.returncode != 0
    places = call("--rpc", {"op":"districts", "query":"cankaya"})
    assert places.returncode == 0 and any("Çankaya" in p["label"] for p in json.loads(places.stdout))
    plan = call("--plan", {"mode":"fixed","at":"23:30","days":32,"close":"after:45"})
    result = json.loads(plan.stdout)
    assert plan.returncode == 0 and result["wake"][0]["days"] == 32 and result["off"][0]["days"] == 64
    assert result["off"][0]["at"].endswith("T00:15:00")
    invalid = call("--plan", {"mode":"fixed","at":"23:30","days":0,"close":"manual"})
    assert invalid.returncode != 0
