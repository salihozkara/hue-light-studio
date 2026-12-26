"""Check local documentation links, source access and package contents."""

import argparse
import re
import zipfile
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[2]
DOCUMENTS = ["README", "CONTRIBUTING", "docs/guide", "docs/architecture",
             "docs/testing", "docs/licenses"]
REQUIRED = ["LICENSE", "licenses/qt-notice.txt", "licenses/qt-third-party.txt",
            "licenses/LGPL-3.0.txt", "licenses/GPL-3.0.txt", "licenses/rust-dependencies.txt"]


def check(condition, error):
    if not condition:
        raise SystemExit(error)


def verify_documents():
    for base in DOCUMENTS:
        for language in ("", ".tr"):
            path = ROOT / f"{base}{language}.md"
            text = path.read_text(encoding="utf-8")
            counterpart = Path(base).name + (".md" if language else ".tr.md")
            check(f"]({counterpart})" in text, f"Missing language switch in {path}")
            for link in re.findall(r"\]\(([^)]+)\)", text):
                if link.startswith("https://"):
                    continue
                file, _, fragment = link.partition("#")
                target = (path.parent / file).resolve() if file else path
                check(target.is_relative_to(ROOT) and target.is_file(), f"Broken link in {path}: {link}")
                if fragment:
                    headings = re.findall(r"^#+ (.+)$", target.read_text(encoding="utf-8"), re.M)
                    anchors = {h.lower().replace(" ", "-") for h in headings}
                    check(fragment in anchors, f"Missing heading in {path}: {link}")


def verify_package(package):
    if package.is_dir():
        names = {p.relative_to(package).as_posix() for p in package.rglob("*") if p.is_file()}
    else:
        with zipfile.ZipFile(package) as archive:
            names = {p.replace("\\", "/") for p in archive.namelist()}
    for file in REQUIRED + [base + lang for base in DOCUMENTS for lang in (".md", ".tr.md")]:
        paths = [PurePosixPath(file)]
        if file.startswith("licenses/"):
            paths.append(PurePosixPath("notices") / paths[0].name)
        check(any(name == str(p) or name.endswith("/" + str(p)) for name in names for p in paths),
              f"Package missing {file}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("package", nargs="?", type=Path)
    args = parser.parse_args()
    verify_documents()
    for file in REQUIRED:
        check((ROOT / file).stat().st_size > 0, f"Empty {file}")
    if args.package:
        verify_package(args.package)
    print("Distribution checks passed")
