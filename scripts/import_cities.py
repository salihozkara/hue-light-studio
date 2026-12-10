"""Build the offline city index from the three GeoNames dump files in a directory."""
import csv
import io
import sys
import unicodedata
import zipfile
from pathlib import Path


def normalize(text):
    return "".join(c for c in unicodedata.normalize("NFKD", text.strip().casefold().replace("ı", "i"))
                   if not unicodedata.combining(c))


def records(file):
    return (line.rstrip("\n").split("\t") for line in file if not line.startswith("#"))


def main(source, output):
    with (source / "countryInfo.txt").open(encoding="utf-8") as countries:
        country = {row[0]: row[4] for row in records(countries)}
    with (source / "admin1CodesASCII.txt").open(encoding="utf-8") as areas:
        area = {row[0]: row[1] for row in records(areas)}
    cities = []
    with zipfile.ZipFile(source / "cities15000.zip") as archive, archive.open("cities15000.txt") as data:
        for row in records(io.TextIOWrapper(data, encoding="utf-8")):
            code = row[8]
            if code == "TR":  # Turkish districts have their own official calendar identifiers.
                continue
            region = area.get(code + "." + row[10], "")
            label = ", ".join(dict.fromkeys(x for x in [row[1], region, country[code]] if x))
            aliases = dict.fromkeys(normalize(x) for x in [row[1], row[2], *row[3].split(",")] if x)
            cities.append((int(row[14] or 0), [row[0], row[1], label, row[4]+","+row[5], code, "|".join(aliases)]))
    with output.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.writer(handle, delimiter="\t", lineterminator="\n", quoting=csv.QUOTE_NONE, quotechar=None)
        for _, row in sorted(cities, key=lambda city: (-city[0], city[1][0])):
            writer.writerow(row)


if __name__ == "__main__":
    main(Path(sys.argv[1]), Path(__file__).resolve().parents[1] / "data/world-cities.tsv")
