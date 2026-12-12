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
    # A damaged profile must not disappear behind first-time setup.
    device_file = Path(tmp) / ("device.txt" if sys.platform == "win32" else "device.json")
    device_file.write_text("invalid", encoding="utf8")
    broken = call("--rpc", {"op":"device"})
    assert broken.returncode != 0 and broken.stderr
    device_file.unlink()
    assert call("--rpc", {"op":"control", "deviceId":"sample"}).returncode != 0
    missing = call("--rpc", {"op":"status"})
    assert missing.returncode != 0
    places = call("--rpc", {"op":"districts", "query":"cankaya"})
    assert places.returncode == 0 and any("Çankaya" in p["label"] for p in json.loads(places.stdout))
    for term, city in [("Londra","geo:2643743"),("Tokyo","geo:1850147"),("Çankaya","ankara/cankaya")]:
        response = call("--rpc", {"op":"locations", "query":term})
        assert response.returncode == 0, response.stderr
        results = json.loads(response.stdout)
        assert len(results) <= 24 and city in [r["id"] for r in results], (term, results)
    assert json.loads(call("--rpc", {"op":"locations","query":""}).stdout) == []
    plan = call("--plan", {"mode":"fixed","at":"23:30","days":32,"close":"after:45"})
    result = json.loads(plan.stdout)
    assert plan.returncode == 0 and result["wake"][0]["days"] == 32 and result["off"][0]["days"] == 64
    assert result["off"][0]["at"].endswith("T00:15:00")
    invalid = call("--plan", {"mode":"fixed","at":"23:30","days":0,"close":"manual"})
    assert invalid.returncode != 0

    rule = dict(id="sample", name="Evening", enabled=True, mode="fixed", place="",
                district="", hint="", time="23:45", days=127, close="after:30",
                light="brightness", value=60, next=None, skip=None)
    request = {"op":"preview", "routine":rule}
    rows = json.loads(call("--rpc", request).stdout)
    assert len(rows) == 7 and all(row["end"].endswith("T00:15:00") for row in rows)
    assert all(not row["conflicts"] for row in rows)
    request["peers"] = [{"id":"other","name":"Study","close":"manual",
                         "upcoming":[rows[0]["end"]],"nextOff":None}]
    assert json.loads(call("--rpc", request).stdout)[0]["conflicts"] == ["Study"]
    rule.update(close="manual")
    assert json.loads(call("--rpc", request).stdout)[0]["end"] is None
    assert not (Path(tmp) / "routines.json").exists()
    assert call("--rpc", {"op":"preview","routine":dict(rule,days=0)}).returncode != 0

    if sys.platform in ("darwin", "linux"):
        # Preload only this temporary store. No login agent or system timer is registered.
        from datetime import date, timedelta
        tomorrow = date.today() + timedelta(days=1)
        first = f"{tomorrow}T23:30:00"
        rule = dict(id="fixture", name="Reading", enabled=True, mode="fixed", place="",
                    district="", hint="", time="23:30", days=127, close="after:45",
                    light="brightness", value=60, next=None, skip=None)
        store = Path(tmp) / "routines.json"
        store.write_text(json.dumps({"entries":[{"rule":rule, "starts":[first],
                         "pending_off":None,"refreshed":str(date.today())}]}))
        def current():
            response = call("--rpc", {"op":"routines"})
            assert response.returncode == 0, response.stderr
            return json.loads(response.stdout)[0]
        def change(action, expected=None):
            return call("--rpc", {"op":"routineAction","id":"fixture",
                             "action":action,"expected":expected})
        assert current()["next"] == first[:16]
        assert change("Skip", "2000-01-01T00:00").returncode != 0
        assert change("Skip", first[:16]).returncode == 0
        assert current()["skip"] == first[:16]
        assert change("UndoSkip", first[:16]).returncode == 0
        assert current()["skip"] is None
        assert change("Disable").returncode == 0 and current()["next"] is None
        assert change("Enable").returncode == 0 and current()["next"] is not None
        assert change("Delete").returncode == 0
        assert json.loads(call("--rpc", {"op":"routines"}).stdout) == []
