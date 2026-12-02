"""Check page layout invariants, team metadata and UML inventory in the deliverables."""
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
IDS = "20210581_20230160_20240396"
REPORTS = [
    f"TA_Name_{IDS}_phase1.pdf",
    f"TA_Name_{IDS}_Phase2.pdf",
    f"Requirements_Elicitation_{IDS}.pdf",
    f"Prototype_Report_{IDS}.pdf",
]


def lines(page):
    return [line.strip().replace("\u2060", "") for line in page.splitlines() if line.strip()]


def main():
    for name in REPORTS:
        pdf = ROOT / "deliverables" / name
        layout = subprocess.check_output(["pdftotext", "-layout", str(pdf), "-"], encoding="utf-8")
        pages = layout.split("\f")[:-1]
        contents = lines(pages[0])
        assert contents[0] == "Contents" and contents[-1] == "1", name
        for value in ("20210581", "20230160", "20240396", "عمرو خالد دردير"):
            assert value in pages[1], (name, value)
        assert "1 December 2026" not in layout, name
        for item in contents[1:-1]:
            heading, page = re.split(r"\s+(?:\.\s*){3,}", item, maxsplit=1)
            body = lines(pages[int(page) - 1])
            assert body[0] == heading, (name, heading, body[0])
        print(f"{name}: {len(pages)} pages, Contents and section page starts verified")
    uml = ROOT / "uml"
    source = {p.stem for p in (uml / "source").glob("*.puml")}
    renders = {p.stem for p in (uml / "rendered").glob("*.svg")}
    assert len(source) == 15 and source == renders
    for diagram in (uml / "rendered").glob("*.svg"):
        assert "<svg" in diagram.read_text(encoding="utf-8"), diagram.name
    print("All 15 UML sources have matching SVG diagrams")


if __name__ == "__main__":
    main()
