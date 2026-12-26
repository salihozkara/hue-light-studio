"""Generate the Qt third-party index from checksum-verified source modules."""

import argparse
import hashlib
import json
import posixpath
import tarfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VERSION = "6.8.3"
SOURCE = "https://download.qt.io/archive/qt/6.8/6.8.3/submodules/"
DIGESTS = {
    "qtbase": "56001b905601bb9023d399f3ba780d7fa940f3e4861e496a7c490331f49e0b80",
    "qtdeclarative": "1f03a2b8f5588b4face7da87926e9b2c1372b3a32157c52df07a75067a9db1af",
    "qtsvg": "35eb516460f00f264eb504baa253432384351cf23fb9980a5857190e8deef438",
    "qttranslations": "c3c61d79c3d8fe316a20b3617c64673ce5b5519b2e45535f49bee313152fa531",
}


def attribution(archive):
    entries, files = [], {}
    with tarfile.open(archive, "r|xz") as source:
        for item in source:
            if not item.isfile():
                continue
            path = item.name.split("/", 1)[-1]
            if path.startswith(("tests/", "examples/", "doc/")):
                continue
            name = posixpath.basename(path).lower()
            if name == "qt_attribution.json":
                # Some Qt copyright strings contain literal line breaks.
                meta = json.loads(source.extractfile(item).read(), strict=False)
                for entry in meta if isinstance(meta, list) else [meta]:
                    entries.append((posixpath.dirname(path), entry))
            elif ("license" in name or path.startswith("LICENSES/") or
                  name.startswith(("copy", "notice", "licence", "readme", "legal", "authors"))):
                files[path] = source.extractfile(item).read()
    return entries, files


def generate(directory):
    result = [
        f"Qt {VERSION} | Third-party notices", "",
        "This inventory includes optional components in the source modules.",
        "Actual plugins and system libraries vary by platform. The source URLs",
        "include the sources of bundled components under their respective terms.", "",
    ]
    for module, expected in DIGESTS.items():
        archive = directory / f"{module}-everywhere-src-{VERSION}.tar.xz"
        if hashlib.sha256(archive.read_bytes()).hexdigest() != expected:
            raise ValueError(f"Incorrect Qt source archive: {archive.name}")
        entries, files = attribution(archive)
        result.extend([module, SOURCE + archive.name, "SHA256 " + expected, ""])
        if module == "qttranslations":
            result.extend(["Qt translations | BSD-3-Clause", files["LICENSES/BSD-3-Clause.txt"]
                           .decode().replace("<year> <owner>", "The Qt Company Ltd. and contributors"), ""])
        for root, entry in sorted(entries, key=lambda pair: pair[1]["Id"]):
            result.extend([entry["Name"], entry["License"]])
            copyright_text = entry.get("Copyright") or []
            result.extend(copyright_text if isinstance(copyright_text, list) else [copyright_text])
            names = entry.get("LicenseFiles") or [entry.get("LicenseFile")]
            for name in names:
                key = (posixpath.normpath(posixpath.join(root, name)) if name else
                       f"LICENSES/{entry['LicenseId']}.txt")
                result.extend(["", files[key].decode("utf-8-sig").strip(), ""])
    return "\n".join(line.rstrip() for line in "\n".join(result).splitlines()).rstrip() + "\n"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path, help="directory containing the four Qt tar.xz files")
    args = parser.parse_args()
    output = ROOT / "licenses" / "qt-third-party.txt"
    text = generate(args.directory)
    with output.open("w", encoding="utf-8", newline="\n") as file:
        file.write(text)
