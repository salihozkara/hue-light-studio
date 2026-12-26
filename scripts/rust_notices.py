"""Collect redistributable Rust notices from the locked desktop dependency trees."""

import argparse
import json
import subprocess
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "licenses" / "rust-dependencies.txt"
INPUTS = ROOT / "scripts" / "license-inputs"
TARGETS = {
    "Windows": "x86_64-pc-windows-msvc",
    "Apple silicon": "aarch64-apple-darwin",
    "Intel Mac": "x86_64-apple-darwin",
    "Linux": "x86_64-unknown-linux-gnu",
}

# These crates omit the workspace license file from their published archive.
# Pin the upstream license to the revision recorded in .cargo_vcs_info.json.
WORKSPACE_LICENSES = {
    "block2": ("4fc083f1c6d6784577e38b0ee8dbd344481e2fd2", "objc2-MIT.txt"),
    "objc-sys": ("4fc083f1c6d6784577e38b0ee8dbd344481e2fd2", "objc2-MIT.txt"),
    "objc2": ("5237cbf081d04ef75a1f6a207b4018e7c1ae7438", "objc2-MIT.txt"),
    "objc2-core-bluetooth": ("e282618be4c3a3b9542957e0c8540e9588472ce8", "objc2-MIT.txt"),
    "objc2-foundation": ("e282618be4c3a3b9542957e0c8540e9588472ce8", "objc2-MIT.txt"),
    "objc2-encode": ("8d214f5477365ffcbcbb7de058c86ed9a518efb7", "objc2-MIT.txt"),
    "bluez-async": ("6c0204b0e28804cc8b4937eec43cba9c72e0bfd5", "bluez-MIT.txt"),
    "bluez-generated": ("0162fe1f036e7ceef218db49e8d034692b80f8ca", "bluez-MIT.txt"),
}


def cargo(*args):
    return subprocess.check_output(
        ["cargo", *args, "--locked", "--color", "never"], cwd=ROOT, encoding="utf-8"
    )


def platforms():
    result = defaultdict(list)
    for label, target in TARGETS.items():
        tree = cargo("tree", "--target", target, "-e", "normal", "--prefix", "none", "-f", "{p}")
        for line in sorted(set(tree.splitlines())):
            name, version, *_ = line.split()
            key = (name, version.removeprefix("v"))
            if label not in result[key]:
                result[key].append(label)
    return result


def notices(package):
    directory = Path(package["manifest_path"]).parent
    name = package["name"]
    if name in WORKSPACE_LICENSES:
        revision, filename = WORKSPACE_LICENSES[name]
        info = json.loads((directory / ".cargo_vcs_info.json").read_text(encoding="utf-8"))
        if info["git"]["sha1"] != revision:
            raise ValueError(f"Review the upstream license for {name}")
        return [INPUTS / filename]
    files = {p.name.lower(): p for p in directory.iterdir() if p.is_file()}
    # Choose MIT for dual-licensed crates. Keep additional notices and
    # compound terms (including the Unicode license and btleplug's BSD text).
    selected = next((files[n] for n in ("license-mit", "license-mit.md", "license",
                                        "license.txt", "license.md") if n in files), None)
    if not selected:
        raise ValueError(f"Review the license for {name}")
    return [selected] + [files[n] for n in ("license-unicode", "copyright", "notice", "copying")
                         if n in files]


def generate():
    packages = json.loads(cargo("metadata", "--format-version=1"))["packages"]
    targets = platforms()
    texts = {}
    contents = []
    for package in sorted(packages, key=lambda p: (p["name"], p["version"])):
        name, version = package["name"], package["version"]
        labels = targets.pop((name, version), [])
        if not labels or package["source"] is None:
            continue
        if not package["source"].startswith("registry+") or not package["license"]:
            raise ValueError(f"Review the source and terms for {name}")
        references = []
        for doc in notices(package):
            text = "\n".join(s.rstrip() for s in doc.read_text(encoding="utf-8-sig").splitlines()).strip()
            if not text:
                raise ValueError(f"Empty notice for {name}")
            references.append(texts.setdefault(text, len(texts) + 1))
        contents.extend([
            f"{name} {version}  |  {', '.join(labels)}",
            f"Declared license: {package['license']}  |  Notices: {', '.join(map(str, references))}",
            f"Source: https://crates.io/api/v1/crates/{name}/{version}/download",
            "",
        ])
    if targets or not contents:
        raise ValueError(f"Unexpected Cargo dependency inventory: {targets}")
    header = [
        "Hue Light Studio | Rust dependencies",
        "====================================",
        "",
        "The index covers normal dependencies of the desktop targets in Cargo.lock.",
        "Use the source URL for a specific version to obtain its unmodified source.",
        "On macOS and Linux, option-ext is available under MPL 2.0. Its source is at",
        "https://crates.io/api/v1/crates/option-ext/0.2.0/download",
        "The MPL applies to that component. Its terms are reproduced below.",
        "",
    ]
    for text, number in texts.items():
        contents.extend([f"--- Notice {number} ---", "", text, ""])
    return "\n".join(header + contents)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="fail if the shipped notices are stale")
    args = parser.parse_args()
    result = generate()
    if args.check:
        if OUTPUT.read_text(encoding="utf-8") != result:
            raise SystemExit("Run python scripts/rust_notices.py and review changed licenses.")
    else:
        with OUTPUT.open("w", encoding="utf-8", newline="\n") as file:
            file.write(result)
