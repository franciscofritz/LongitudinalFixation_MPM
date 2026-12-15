"""Extract Word documents to numbered plain-text markdown for cross-checking."""

from __future__ import annotations

import argparse
import re
import zipfile
from pathlib import Path
from xml.etree import ElementTree as ET

W = "{http://schemas.openxmlformats.org/wordprocessingml/2006/main}"


def paragraph_text(para: ET.Element) -> str:
    parts: list[str] = []
    for node in para.iter():
        if node.tag == f"{W}t" and node.text:
            parts.append(node.text)
        elif node.tag == f"{W}tab":
            parts.append("\t")
        elif node.tag == f"{W}br":
            parts.append(" ")
    return re.sub(r"\s+", " ", "".join(parts)).strip()


def paragraph_flags(para: ET.Element) -> list[str]:
    bold_runs = 0
    total_runs = 0
    highlights: set[str] = set()
    colors: set[str] = set()

    for run in para.findall(f"{W}r"):
        text = "".join(t.text or "" for t in run.findall(f"{W}t"))
        if not text.strip():
            continue
        total_runs += 1
        r_pr = run.find(f"{W}rPr")
        if r_pr is None:
            continue
        if r_pr.find(f"{W}b") is not None:
            bold_runs += 1
        highlight = r_pr.find(f"{W}highlight")
        if highlight is not None:
            value = (highlight.get(f"{W}val") or "").lower()
            if value and value != "none":
                highlights.add(value)
        shading = r_pr.find(f"{W}shd")
        if shading is not None:
            fill = (shading.get(f"{W}fill") or "").lower()
            if fill and fill not in {"auto", "ffffff", "white"}:
                highlights.add(f"fill:{fill}")
        color = r_pr.find(f"{W}color")
        if color is not None:
            value = (color.get(f"{W}val") or "").lower()
            if value and value not in {"auto", "000000"}:
                colors.add(value)

    flags: list[str] = []
    if total_runs and bold_runs == total_runs:
        flags.append("bold")
    for highlight in sorted(highlights):
        if highlight.startswith("fill:"):
            flags.append(f"hl:{highlight[5:]}")
        else:
            flags.append(f"hl:{highlight}")
    for color in sorted(colors):
        flags.append(f"color:{color}")
    if highlights:
        flags.append("hl:none" if not any(f.startswith("hl:") and f != "hl:none" for f in flags) else "")
    flags = [f for f in flags if f]
    if colors and not any(f.startswith("hl:") for f in flags):
        flags.append("hl:none")
    return flags


def extract_docx(docx_path: Path) -> list[str]:
    with zipfile.ZipFile(docx_path) as archive:
        root = ET.fromstring(archive.read("word/document.xml"))

    lines: list[str] = []
    line_no = 0
    for para in root.findall(f".//{W}body/{W}p"):
        text = paragraph_text(para)
        if not text:
            continue
        line_no += 1
        flags = paragraph_flags(para)
        prefix = f"{line_no:03d}"
        if flags:
            prefix += " [" + ", ".join(flags) + "]"
        lines.append(f"{prefix}| {text}")
    return lines


def main() -> None:
    revision = Path(__file__).resolve().parents[1]
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "docx",
        nargs="*",
        type=Path,
        help="DOCX files to extract (default: the three revision manuscripts)",
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=revision / "_extracted",
        help="Output directory for .md extracts",
    )
    args = parser.parse_args()

    default_jobs = [
        (revision / "LongitudinalRelaxometry_Manuscript_FJ25.docx", "LongitudinalRelaxometry_Manuscript_FJ25.md"),
        (
            revision / "ReviewersComments_CharacterisationExVivoMPM.docx",
            "ReviewersComments_CharacterisationExVivoMPM.md",
        ),
        (revision / "SupplementaryMaterial_v7_revised.docx", "SupplementaryMaterial_v7_revised.md"),
    ]

    jobs: list[tuple[Path, str]]
    if args.docx:
        jobs = [(path, path.stem + ".md") for path in args.docx]
    else:
        jobs = default_jobs

    args.out_dir.mkdir(parents=True, exist_ok=True)
    for docx_path, out_name in jobs:
        if not docx_path.exists():
            raise FileNotFoundError(docx_path)
        lines = extract_docx(docx_path)
        out_path = args.out_dir / out_name
        out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
        print(f"Wrote {out_path} ({len(lines)} lines) from {docx_path.name}")


if __name__ == "__main__":
    main()
