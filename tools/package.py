"""Package the rebuilt reports, editable UML, Flutter source and evaluation APK."""
from hashlib import sha256
from pathlib import Path
import subprocess
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "deliverables"
IDS = "20210581_20230160_20240396"


def main():
    paths = subprocess.check_output(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
        cwd=ROOT,
        encoding="utf-8",
    )
    source = sorted({name for name in paths.split("\0") if name})
    reports = [
        f"TA_Name_{IDS}_phase1.pdf",
        f"TA_Name_{IDS}_Phase2.pdf",
        f"Requirements_Elicitation_{IDS}.pdf",
        f"Prototype_Report_{IDS}.pdf",
    ]
    binaries = {f"reports/{name}": OUTPUT / name for name in reports}
    binaries["android/Personal_Assistant_Android.apk"] = OUTPUT / "Personal_Assistant_Android.apk"
    archive = OUTPUT / f"Personal_Assistant_Three_Phases_{IDS}.zip"
    pending = archive.with_suffix(".zip.tmp")
    with ZipFile(pending, "w", ZIP_DEFLATED, compresslevel=6) as package:
        for name in source:
            package.write(ROOT / name, f"source/{name}")
        for name, path in binaries.items():
            package.write(path, name, compress_type=ZIP_STORED)
    with ZipFile(pending) as package:
        corrupt = package.testzip()
        if corrupt:
            raise RuntimeError(f"Archive check failed: {corrupt}")
        for name, path in binaries.items():
            if sha256(package.read(name)).digest() != sha256(path.read_bytes()).digest():
                raise RuntimeError(f"Artifact mismatch: {name}")
    pending.replace(archive)
    print(f"{archive.name}: {len(source)} source files and {len(binaries)} checked binary artifacts")


if __name__ == "__main__":
    main()
