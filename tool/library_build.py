#!/usr/bin/env python3
"""يبني ملفات المكتبة من نصوص OpenITI ويطلّع manifest التطبيق بيقراه.

المبدأ: إضافة كتاب = سطر في tool/library_sources.json، مش كود جديد.

المدخل: ملف نصي بصيغة OpenITI mARkdown.
المخرج: content/<id>-v<NN>.json لكل جزء + content/library-index.json.

الاستخدام:
    python3 tool/library_build.py --fetch        # ينزّل المصادر ثم يبني
    python3 tool/library_build.py                # يبني من الكاش المحلي
    python3 tool/library_build.py --check        # يبني ويتحقق من المخرجات
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
CACHE = os.path.join(HERE, ".cache")
OUT = os.path.join(ROOT, "content")

# علامة صفحة في مخطوط OpenITI: PageV02P0257
PAGE_RE = re.compile(r"PageV(\d+)P(\d+)")
# مرجع صفحة بصيغة المكتبة الشاملة: [1/ 342]
BRACKET_PAGE_RE = re.compile(r"\[\s*(\d+)\s*/\s*(\d+)\s*\]")
# علامة ورقة مخطوطة: ms0491
MS_RE = re.compile(r"(?<![^\s])ms\d{3,}(?![^\s])")
# حاشية المحقق في المتن: (¬1)
NOTE_RE = re.compile(r"\(¬\s*\d+\s*\)")
# وسوم تعليق OpenITI: @HAD0126 و @QUR@
AT_RE = re.compile(r"@[A-Z]{2,}[0-9]*@?")
# علامة بنية شاردة في وسط السطر (أثر تحويل، مش جزء من النص)
STRAY_HASH_RE = re.compile(r"(?<=\s)#+(?=\s|$)")
# قوس مربع شاردة لوحده (بقية هامش انقسم)
LONE_BRACKET_RE = re.compile(r"(?<=\s)[\[\]](?=\s|$)")
HEADING_RE = re.compile(r"^###( *\|+) *(.*)$")
# بادئات OpenITI التلقائية على العناوين
AUTO_PREFIX_RE = re.compile(r"^(?:AUTO|AUT|CHECK|EDITOR\|)\s*")
# حرف عربي واحد على الأقل: فقرة من غير حرف عربي زخرفة مش نص
ARABIC_LETTER_RE = re.compile(r"[\u0621-\u064A]")
# أنماط محتوى المحقق اللي بتتشال من المتن
EDITORIAL_LINE_RE = re.compile(r"^(?:\[\d+\]|\(¬\d+\))")


class Chapter:
    __slots__ = ("level", "title", "paras", "page", "continuation")

    def __init__(
        self, level: int, title: str, page: int | None, continuation: bool = False
    ) -> None:
        self.level = level
        self.title = title
        self.paras: list[str] = []
        self.page = page
        self.continuation = continuation

    def as_json(self) -> dict:
        return {
            "l": self.level,
            "t": self.title,
            "p": self.paras,
            "pg": self.page,
        }


def read_meta(lines: list[str]) -> dict:
    """يقرأ بلوك #META# كامل كما هو، عشان يتحفظ كدليل مصدر."""
    meta: dict[str, str] = {}
    for line in lines:
        if line.startswith("#META#Header#End#"):
            break
        if not line.startswith("#META#"):
            continue
        body = line[len("#META#") :].strip()
        if not body:
            continue
        if "\t::" in body:
            key, _, value = body.partition("\t::")
            meta[key.strip()] = value.strip()
        elif ":" in body:
            key, _, value = body.partition(":")
            meta[key.strip()] = value.strip()
    return meta


def parse(text: str, spec: dict) -> tuple[dict, dict[int, list[Chapter]]]:
    """يحوّل نص OpenITI لقاموس meta وأجزاء، كل جزء فيه فصوله.

    قواعد mARkdown المستخدمة:
      ### |        عنوان مستوى أول
      ### ||       عنوان مستوى تاني (وهكذا لكل خط زيادة)
      # نص         سطر نص، بداية فقرة
      ~~نص         تكملة نفس الفقرة (سطر ملفوف)
      PageVxxPyyy  علامة صفحة، بتحدد الجزء
      msNNN        علامة ورقة مخطوطة
    """
    if text.startswith("\ufeff"):
        text = text[1:]
    lines = text.split("\n")
    meta = read_meta(lines)

    drop_heads = [re.compile(p) for p in spec.get("dropHeadingPatterns") or []]
    drop_lines = [re.compile(p) for p in spec.get("dropLinePatterns") or []]
    start_at = spec.get("startAtHeading")
    start_re = re.compile(start_at) if start_at else None
    started = start_re is None

    volumes: dict[int, list[Chapter]] = {}
    volume = 1
    page: int | None = None
    chapter = Chapter(0, "", None)
    buffer: list[str] = []
    skipping = False  # جوه قسم محرر بنتخطاه

    def flush_para() -> None:
        nonlocal buffer
        if not buffer:
            return
        if not skipping:
            para = " ".join(part for part in buffer if part).strip()
            para = re.sub(r"\s{2,}", " ", para)
            if para and ARABIC_LETTER_RE.search(para):
                chapter.paras.append(para)
        buffer = []

    def flush_chapter() -> None:
        nonlocal chapter
        flush_para()
        # فصل تكملة فاضي (الجزء اتغيّر والعنوان جه بعده) مش بنكتبه.
        keep = chapter.paras or (chapter.title and not chapter.continuation)
        if keep:
            volumes.setdefault(volume, []).append(chapter)
        chapter = Chapter(chapter.level, "", chapter.page)

    for raw in lines:
        line = raw.rstrip()

        if line.startswith("#META#") or line.startswith("######"):
            continue

        # علامات الصفحة والورقة بتتشال من النص، والجزء بيتحدّد منها.
        for match in PAGE_RE.finditer(line):
            found = int(match.group(1))
            if found != volume:
                # الجزء اتغيّر: نقفل الفصل الحالي عشان يفضل جوه جزئه، والباقي
                # من نفس الفصل يكمّل في الجزء الجديد بعنوان واضح إنه تكملة.
                flush_para()
                if chapter.paras:
                    volumes.setdefault(volume, []).append(chapter)
                    title = chapter.title
                    chapter = Chapter(
                        chapter.level,
                        f"{title} (تكملة)" if title else "",
                        chapter.page,
                        continuation=True,
                    )
                else:
                    chapter = Chapter(chapter.level, chapter.title, chapter.page)
                volume = found
            page = int(match.group(2))
            if chapter.page is None:
                chapter.page = page
        for match in BRACKET_PAGE_RE.finditer(line):
            page = int(match.group(2))
            if chapter.page is None:
                chapter.page = page

        if EDITORIAL_LINE_RE.match(line.strip()):
            continue
        line = PAGE_RE.sub("", line)
        line = BRACKET_PAGE_RE.sub("", line)
        line = MS_RE.sub("", line)
        line = NOTE_RE.sub("", line)
        line = AT_RE.sub("", line)

        heading = HEADING_RE.match(line)
        if heading:
            raw_title = heading.group(2).strip()
            title = AUTO_PREFIX_RE.sub("", raw_title).strip()
            # العنوان بيقفل الفصل اللي قبله قبل أي قرار عن نفسه.
            flush_chapter()
            if start_re is not None and not started:
                if start_re.search(raw_title) or start_re.search(title):
                    started = True
                else:
                    skipping = True
                    continue
            skipping = any(
                p.search(title) or p.search(raw_title) for p in drop_heads
            )
            if skipping:
                chapter.paras = []
                chapter.title = ""
                continue
            if not title:
                # عنوان فاضي بعد التنضيف: مش عنوان، سيبنا مكانه.
                continue
            chapter.level = len(heading.group(1).replace(" ", ""))
            chapter.title = title
            continue

        line = STRAY_HASH_RE.sub(" ", line)
        line = LONE_BRACKET_RE.sub("", line)
        if EDITORIAL_LINE_RE.match(line.strip()):
            continue

        if not started:
            continue

        if line.startswith("~~"):
            if not skipping:
                buffer.append(line[2:].strip())
            continue
        if line.startswith("# "):
            flush_para()
            buffer.append(line[2:].strip())
            continue
        if line.startswith("#") and len(line) > 1 and not line.startswith("##"):
            flush_para()
            buffer.append(line[1:].strip())
            continue
        if not line:
            flush_para()
            continue
        # سطر نص عادي (نادر) — بنضمه للفقرة الحالية.
        if not skipping and line:
            buffer.append(line.strip())

    flush_chapter()
    volumes = {v: cs for v, cs in volumes.items() if cs}
    return meta, volumes


def fetch(url: str) -> bytes:
    request = urllib.request.Request(url, headers={"User-Agent": "reda-library-build"})
    with urllib.request.urlopen(request, timeout=180) as response:
        return response.read()


def source_text(spec: dict, do_fetch: bool) -> tuple[str, str]:
    """بيرجّع نص المصدر ورابطه، وينزّله للكاش لو مش موجود."""
    if spec.get("localFile"):
        # مصدر محلي (اختبارات خط الإنتاج): بنقراه زي ما هو بدون شبكة.
        path = os.path.join(ROOT, spec["localFile"])
        with open(path, "rb") as handle:
            return handle.read().decode("utf-8", "replace"), spec["localFile"]
    url = f"https://raw.githubusercontent.com/{spec['repo']}/master/{spec['path']}/{spec['file']}"
    os.makedirs(CACHE, exist_ok=True)
    cached = os.path.join(CACHE, spec["file"])
    if do_fetch or not os.path.exists(cached):
        data = fetch(url)
        with open(cached, "wb") as handle:
            handle.write(data)
    with open(cached, "rb") as handle:
        return handle.read().decode("utf-8", "replace"), url


def build_book(spec: dict, do_fetch: bool, out_dir: str) -> dict:
    text, url = source_text(spec, do_fetch)
    meta, volumes = parse(text, spec)
    if not volumes:
        raise SystemExit(f"{spec['id']}: مفيش أي فصول اتقرأت من المصدر")

    book_dir = spec["id"]
    files = []
    chapters_total = 0
    paras_total = 0
    words_total = 0
    for volume in sorted(volumes):
        chapters = volumes[volume]
        payload = {
            "book": spec["id"],
            "volume": volume,
            "chapters": [c.as_json() for c in chapters],
        }
        blob = json.dumps(payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        # أسماء مسطّحة: أصول الإصدار على GitHub مابتدعمش "/" في اسم الأصل.
        name = f"{book_dir}-v{volume:02d}.json"
        target = os.path.join(out_dir, name)
        os.makedirs(os.path.dirname(target), exist_ok=True)
        with open(target, "wb") as handle:
            handle.write(blob)
        chapters_total += len(chapters)
        paras_total += sum(len(c.paras) for c in chapters)
        words_total += sum(len(p.split()) for c in chapters for p in c.paras)
        files.append(
            {
                "volume": volume,
                "name": name,
                "bytes": len(blob),
                "sha256": hashlib.sha256(blob).hexdigest(),
                "chapters": len(chapters),
            }
        )

    source_sha = hashlib.sha256(text.encode("utf-8")).hexdigest()
    return {
        "id": spec["id"],
        "title": spec["title"],
        "author": spec["author"],
        "authorFull": spec.get("authorFull"),
        "authorDied": spec.get("authorDied"),
        "editor": spec.get("editor"),
        "publisher": spec.get("publisher"),
        "edition": spec.get("edition"),
        "intro": spec.get("intro"),
        "volumes": len(files),
        "chapters": chapters_total,
        "paragraphs": paras_total,
        "words": words_total,
        "totalBytes": sum(f["bytes"] for f in files),
        "files": files,
        "source": {
            "corpus": "OpenITI",
            "uri": spec["file"],
            "url": url,
            "sha256": source_sha,
            "meta": {
                k: v
                for k, v in meta.items()
                if k
                in {
                    "الكتاب",
                    "المؤلف",
                    "تحقيق",
                    "المحقق",
                    "الناشر",
                    "الطبعة",
                    "عدد الأجزاء",
                    "020.BookTITLE",
                    "010.AuthorNAME",
                    "040.EdEDITOR",
                    "043.EdPUBLISHER",
                    "041.EdNUMBER",
                }
            },
        },
        "licence": {
            "id": "CC-BY-NC-SA-4.0",
            "name": "Creative Commons Attribution-NonCommercial-ShareAlike 4.0",
            "url": "https://creativecommons.org/licenses/by-nc-sa/4.0/",
            "attribution": "OpenITI (https://openiti.org) — CC BY-NC-SA 4.0",
        },
    }


def check(manifest: dict, out_dir: str) -> None:
    """يتأكد إن المخرجات نضيفة ومفيهاش بقايا صيغة OpenITI."""
    problems: list[str] = []
    for book in manifest["books"]:
        if book["chapters"] <= 0:
            problems.append(f"{book['id']}: مفيش فصول")
        if book["words"] <= 0:
            problems.append(f"{book['id']}: مفيش كلمات")
        for entry in book["files"]:
            path = os.path.join(out_dir, entry["name"])
            with open(path, "rb") as handle:
                blob = handle.read()
            if len(blob) != entry["bytes"]:
                problems.append(f"{entry['name']}: الحجم مختلف عن الmanifest")
            payload = json.loads(blob.decode("utf-8"))
            for chapter in payload["chapters"]:
                for para in chapter["p"]:
                    if not para.strip():
                        problems.append(f"{entry['name']}: فقرة فاضية")
                    if "~~" in para or "#META#" in para or PAGE_RE.search(para):
                        problems.append(f"{entry['name']}: بقايا صيغة في النص")
                    if re.search(r"[\ufffd]", para):
                        problems.append(f"{entry['name']}: حرف تالف")
    if problems:
        for problem in problems[:20]:
            print("CHECK FAIL:", problem)
        raise SystemExit(1)
    print("CHECK OK")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--fetch", action="store_true", help="ينزّل المصادر من OpenITI")
    parser.add_argument("--check", action="store_true", help="يتحقق من المخرجات")
    parser.add_argument("--sources", default=os.path.join(HERE, "library_sources.json"))
    parser.add_argument("--out", default=OUT)
    args = parser.parse_args()

    with open(args.sources, encoding="utf-8") as handle:
        config = json.load(handle)

    out_dir = args.out if os.path.isabs(args.out) else os.path.join(ROOT, args.out)
    os.makedirs(out_dir, exist_ok=True)
    books = []
    for spec in config["books"]:
        book = build_book(spec, args.fetch, out_dir)
        books.append(book)
        print(
            f"{book['id']}: {book['volumes']} جزء، {book['chapters']} فصل، "
            f"{book['words']} كلمة، {book['totalBytes']} بايت"
        )

    manifest = {
        "schema": 1,
        "generated": "2026-12-22",
        "attribution": config["source"]["attribution"],
        "books": books,
    }
    path = os.path.join(out_dir, "library-index.json")
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(manifest, handle, ensure_ascii=False, indent=2)
    print("manifest:", path, os.path.getsize(path), "بايت")

    if args.check:
        check(manifest, out_dir)


if __name__ == "__main__":
    main()
