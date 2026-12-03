"""python3 -m unittest tools/tracks/test_analyze.py"""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from analyze import validate  # noqa: E402

ROW = {"file": "a.mp3", "kind": "ambient", "title": "Rain", "license": "CC0", "moods": "rain"}


class ValidateTest(unittest.TestCase):
    def test_ok(self):
        validate([dict(ROW)])

    def test_blank_title(self):
        for title in ["", "  "]:
            with self.assertRaises(SystemExit) as e:
                validate([dict(ROW, title=title)])
            self.assertIn("title", str(e.exception.code))


if __name__ == "__main__":
    unittest.main()
