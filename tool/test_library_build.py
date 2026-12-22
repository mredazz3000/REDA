#!/usr/bin/env python3
"""اختبارات خط إنتاج المكتبة (tool/library_build.py).

بيتأكد إن التحويل من صيغة OpenITI للنص اللي التطبيق بيقراه بيعمل الحاجات
الصح: علامات الصفحات والهوامش بتتشال، كلام المحقق مش بيوصل للمتن، والعناوين
بتفضل بمستوياتها، والأجزاء بتتقسم صح.

بيتشغّل من غير شبكة: المصدر ملف محلي في tool/fixtures.
"""

from __future__ import annotations

import importlib.util
import json
import os
import re
import subprocess
import sys
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def load_tool():
    path = os.path.join(HERE, "library_build.py")
    spec = importlib.util.spec_from_file_location("library_build", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


lb = load_tool()

FIXTURE_SPEC = {
    "dropHeadingPatterns": ["^EDITOR"],
    "dropLinePatterns": ["^\\[\\d+\\]", "^\\(¬\\d+\\)"],
}

SAMPLE = """######OpenITI#

#META# 020.BookTITLE	:: عنوان

#META#Header#End#

PageV01P001

### | EDITOR| مقدمة الناشر
# كلام الناشر.

### | باب أول
# أول فقرة
~~ومكمّلة. ms001
# تاني فقرة PageV01P002

### || فصل فرعي
# نص الفرع.
[1] حاشية المحقق.
(¬2) تعليق المحقق.

PageV02P001

### | باب تاني
# فقرة الجزء التاني @HAD0126 هنا.
"""


class ParseTests(unittest.TestCase):
    def setUp(self) -> None:
        self.meta, self.volumes = lb.parse(SAMPLE, FIXTURE_SPEC)

    def all_text(self) -> str:
        return " ".join(
            para
            for chapters in self.volumes.values()
            for chapter in chapters
            for para in chapter.paras
        )

    def test_meta_is_read(self) -> None:
        self.assertIn("020.BookTITLE", self.meta)
        self.assertEqual(self.meta["020.BookTITLE"], "عنوان")

    def test_page_markers_are_stripped(self) -> None:
        text = self.all_text()
        self.assertNotIn("PageV", text)
        self.assertNotIn("ms001", text)

    def test_openiti_header_is_not_text(self) -> None:
        self.assertNotIn("######OpenITI#", self.all_text())

    def test_wrapped_lines_are_joined_into_one_paragraph(self) -> None:
        first = self.volumes[1][0].paras
        self.assertEqual(first[0], "أول فقرة ومكمّلة.")

    def test_editorial_heading_and_lines_are_dropped(self) -> None:
        text = self.all_text()
        self.assertNotIn("كلام الناشر", text)
        self.assertNotIn("حاشية المحقق", text)
        self.assertNotIn("تعليق المحقق", text)

    def test_openiti_annotation_tags_are_dropped(self) -> None:
        self.assertNotIn("@HAD", self.all_text())

    def test_heading_levels_are_kept(self) -> None:
        levels = [chapter.level for chapter in self.volumes[1]]
        self.assertEqual(levels, [1, 2])

    def test_volumes_are_split_at_page_markers(self) -> None:
        self.assertEqual(sorted(self.volumes), [1, 2])
        self.assertEqual(self.volumes[2][0].title, "باب تاني")

    def test_page_numbers_are_kept_for_citation(self) -> None:
        self.assertEqual(self.volumes[1][0].page, 1)
        self.assertEqual(self.volumes[2][0].page, 1)

    def test_bracket_page_reference_sets_the_page(self) -> None:
        text = "# فقرة [2/ 87] وبعدها كلام."
        _, volumes = lb.parse(text, {"dropHeadingPatterns": [], "dropLinePatterns": []})
        self.assertEqual(volumes[1][0].page, 87)
        self.assertNotIn("[2/ 87]", volumes[1][0].paras[0])

    def test_empty_continuation_chapter_is_not_emitted(self) -> None:
        for chapters in self.volumes.values():
            for chapter in chapters:
                if chapter.title.endswith("(تكملة)"):
                    self.assertTrue(chapter.paras, "فصل تكملة فاضي اتصدّر")

    def test_editorial_patterns_are_configurable_data(self) -> None:
        text = "### | ملاحظة الناشر\n# كلام\n### | باب\n# نص"
        _, volumes = lb.parse(
            text, {"dropHeadingPatterns": ["^ملاحظة"], "dropLinePatterns": []}
        )
        titles = [chapter.title for chapter in volumes[1]]
        self.assertEqual(titles, ["باب"])


class BuildTests(unittest.TestCase):
    def test_build_writes_manifest_and_volumes(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            result = subprocess.run(
                [
                    sys.executable,
                    os.path.join(HERE, "library_build.py"),
                    "--sources",
                    os.path.join(HERE, "fixtures", "sample_sources.json"),
                    "--out",
                    tmp,
                    "--check",
                ],
                capture_output=True,
                text=True,
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            manifest_path = os.path.join(tmp, "library-index.json")
            self.assertTrue(os.path.exists(manifest_path))
            with open(manifest_path, encoding="utf-8") as handle:
                manifest = json.load(handle)
            self.assertEqual(manifest["schema"], 1)
            book = manifest["books"][0]
            self.assertEqual(book["id"], "sample")
            self.assertEqual(book["volumes"], 2)
            self.assertGreater(book["chapters"], 0)
            self.assertGreater(book["words"], 0)
            self.assertEqual(book["totalBytes"], sum(f["bytes"] for f in book["files"]))
            self.assertEqual(len(book["files"]), 2)
            for entry in book["files"]:
                path = os.path.join(tmp, entry["name"])
                with open(path, "rb") as handle:
                    self.assertEqual(len(handle.read()), entry["bytes"])
                self.assertEqual(len(entry["sha256"]), 64)
            self.assertTrue(book["licence"]["id"])
            self.assertTrue(book["source"]["corpus"])

    def test_committed_golden_matches_the_tool(self) -> None:
        """المخرجات المحفوظة في test/fixtures/sample لازم تكون نفس اللي الأداة بتطلعه."""
        golden = os.path.join(ROOT, "test", "fixtures", "sample")
        with tempfile.TemporaryDirectory() as tmp:
            subprocess.run(
                [
                    sys.executable,
                    os.path.join(HERE, "library_build.py"),
                    "--sources",
                    os.path.join(HERE, "fixtures", "sample_sources.json"),
                    "--out",
                    tmp,
                ],
                capture_output=True,
                text=True,
                check=True,
            )
            for name in ("library-index.json", "sample/v01.json", "sample/v02.json"):
                fresh = os.path.join(tmp, name)
                kept = os.path.join(golden, name)
                self.assertTrue(os.path.exists(kept), f"{name} مش محفوظ")
                with open(fresh, "rb") as handle:
                    a = handle.read()
                with open(kept, "rb") as handle:
                    b = handle.read()
                self.assertEqual(
                    a,
                    b,
                    f"{name} اختلف عن المخرجات المحفوظة. شغّل الأداة تاني --out test/fixtures/sample",
                )


if __name__ == "__main__":
    unittest.main(verbosity=2)
