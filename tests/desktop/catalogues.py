"""Check all shipped Qt catalogues against the current QML sources."""
import re
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from collections import Counter
from pathlib import Path

desktop = Path(__file__).resolve().parents[2] / "desktop"


def messages(root):
    for context in root.findall("context"):
        for message in context.findall("message"):
            key = (context.findtext("name"), message.findtext("source"))
            yield key, message.find("translation")


def placeholders(text):
    return Counter(re.findall(r"%L?(?:[1-9][0-9]?|n)", text))


with tempfile.TemporaryDirectory() as directory:
    source = Path(directory) / "source.ts"
    subprocess.run(
        [sys.argv[1], str(desktop / "ui"), "-extensions", "qml",
         "-locations", "none", "-ts", str(source)],
        check=True,
    )
    expected = set(dict(messages(ET.parse(source).getroot())))
    if not expected:
        raise SystemExit("No QML strings found")

errors = []
for catalogue in sorted((desktop / "i18n").glob("studio_*.ts")):
    root = ET.fromstring(catalogue.read_text(encoding="utf-8"))
    code = catalogue.stem[len("studio_"):]
    if root.get("language", "").split("_")[0] != code.split("_")[0]:
        errors.append(f"{catalogue.name} has an incorrect language tag")
    entries = dict(messages(root))
    for key in expected:
        target = entries.get(key)
        if target is None or target.get("type") or not (target.text or "").strip():
            errors.append(f"{code} missing translation for {key}")
        elif placeholders(key[1]) != placeholders(target.text):
            errors.append(f"{code} incorrect placeholders for {key}")
    print(f"{code} checked {len(expected)} messages")

if errors:
    raise SystemExit("\n".join(errors))
