"""Build the four PDF deliverables from the versioned Markdown, TSV and SVG sources."""
import csv
import os
from pathlib import Path
import re
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / "docs"
TEAM = """- Abdulrahman Muhammad Muhammad — Student ID `20210581`
- Ziad Mohamed Ashour Ahmed — Student ID `20230160`
- Amr Khaled Dardir (عمرو خالد دردير) — Student ID `20240396`"""
IDS = "20210581_20230160_20240396"
BREAK = "\n\n```{=typst}\n#pagebreak(weak: true)\n```\n\n"
SETUP = """---
lang: en
papersize: a4
fontsize: 10pt
margin:
  top: 1.8cm
  bottom: 1.8cm
  left: 2cm
  right: 2cm
page-numbering: "1"
toc: true
toc-depth: 2
---

```{=typst}
#pagebreak(weak: true)
#show figure.where(kind: table): set block(breakable: true)
#set table(inset: (x: 4pt, y: 4pt))
#set table.cell(align: left + top, breakable: false)
#set par(justify: false)
#show heading.where(level: 2): set text(fill: rgb("#104D45"))
```
"""


def read(name):
    return (DOCS / name).read_text(encoding="utf-8").strip()


def rows(name):
    with (DOCS / name).open(encoding="utf-8", newline="") as stream:
        return list(csv.DictReader(stream, delimiter="\t"))


def cell(value):
    return value.replace("|", r"\|").replace("\n", " ")


def use_cases():
    entries = rows("use-cases.tsv")
    assert len(entries) >= 6 and len({x["ID"] for x in entries}) == len(entries)
    lead = "| Field | Specification |\n| :---------------------- | :-------------------------------------------------------------- |"
    blocks = []
    for row in entries:
        title = f'### {row["ID"]} — {row["Name"]}'
        details = "\n".join(f"| **{key}** | {cell(value)} |" for key, value in row.items())
        blocks.append(f"{title}\n\n{lead}\n{details}")
    return "\n\n".join(blocks)


def acceptance():
    entries = rows("acceptance.tsv")
    assert len({x["Test"] for x in entries}) == len(entries)
    lead = "| Field | Specification |\n| :---------------------- | :-------------------------------------------------------------- |"
    return "\n\n".join(
        f'### {row["Test"]} — {row["Objective"]}\n\n{lead}\n'
        + "\n".join(f"| **{key}** | {cell(value)} |" for key, value in row.items())
        for row in entries
    )


def document(title, phase, body, file, workspace):
    # Each main section begins on a new page. Subsections flow with their section.
    body = re.sub(r"(?m)^## (?=\S)", BREAK + "## ", body.strip())
    cover = f"""
```{{=typst}}
#text(size: 24pt, weight: "bold", fill: rgb("#104D45"))[Personal Assistant]
#v(6pt)
#text(size: 14pt)[{title}]
#line(length: 100%, stroke: 0.7pt + rgb("#175F53"))
```

**{phase}**

Software Engineering Course Project · Fall 2026

**Team members**

{TEAM}
"""
    source = workspace / f"{file}.md"
    source.write_text(SETUP + cover + body + "\n", encoding="utf-8")
    output = ROOT / "deliverables" / file
    subprocess.run(
        ["pandoc", str(source), "--pdf-engine=typst", "-o", str(output)],
        cwd=DOCS,
        check=True,
    )
    return output


def main():
    (ROOT / "deliverables").mkdir(exist_ok=True)
    baseline = read("srs-baseline.md")
    phase2 = read("phase2-models.md").replace("{{USE_CASES}}", use_cases())
    phase2 = phase2.replace("{{ACCEPTANCE_TESTS}}", acceptance())
    fr = set(re.findall(r"(?m)^\| (FR-\d\d) \|", baseline))
    covered = {f for row in rows("acceptance.tsv") for f in re.findall(r"FR-\d\d", row["Requirement"])}
    assert fr == covered, (fr - covered, covered - fr)
    assert set(re.findall(r"UC-\d\d", baseline)) <= {row["ID"] for row in rows("use-cases.tsv")}
    specs = [
        ("Requirements Specification", "Phase 1 · Requirements Engineering", baseline, f"TA_Name_{IDS}_phase1.pdf"),
        ("Requirements Elicitation", "Phase 1 · Elicitation Evidence", read("elicitation.md"), f"Requirements_Elicitation_{IDS}.pdf"),
        ("Cumulative Requirements Specification", "Phase 2 · Analysis, Modeling and Verification", baseline + "\n\n" + phase2, f"TA_Name_{IDS}_Phase2.pdf"),
        ("Prototype Design and Verification", "Phase 3 · Design, Implementation and Testing", read("phase3-design.md") + "\n\n" + read("verification.md"), f"Prototype_Report_{IDS}.pdf"),
    ]
    with tempfile.TemporaryDirectory() as temp:
        for title, phase, body, filename in specs:
            output = document(title, phase, body, filename, Path(temp))
            print(f"{output.name}: {os.path.getsize(output):,} bytes")


if __name__ == "__main__":
    main()
