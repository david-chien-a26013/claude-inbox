"""herdr-pm line_context.py 的 context 計算。"""
import importlib.util
import json
import os
import tempfile
import unittest

PATH = os.path.join(os.path.dirname(__file__), "..", "skills", "herdr-pm", "line_context.py")
spec = importlib.util.spec_from_file_location("line_context", PATH)
line_context = importlib.util.module_from_spec(spec)
spec.loader.exec_module(line_context)


def usage(fresh, read, write, **extra):
    return {"input_tokens": fresh, "cache_read_input_tokens": read,
            "cache_creation_input_tokens": write, **extra}


class LastContextTest(unittest.TestCase):
    def measure(self, last_usage):
        with tempfile.TemporaryDirectory() as tmp:
            path = os.path.join(tmp, "s.jsonl")
            with open(path, "w") as fh:
                for u in (usage(1, 10, 5), last_usage):
                    fh.write(json.dumps({"type": "assistant", "message": {"usage": u}}) + "\n")
            return line_context.last_context(path)

    def test_without_iterations_uses_top_level(self):
        self.assertEqual(self.measure(usage(2, 1000, 50)), 1052)

    def test_advisor_turn_counts_only_last_main_model_part(self):
        parts = [usage(2, 296446, 5518, type="message"),
                 usage(299157, 0, 0, type="advisor_message"),
                 usage(2, 301964, 1792, type="message")]
        self.assertEqual(self.measure(usage(4, 598410, 7310, iterations=parts)), 303758)


if __name__ == "__main__":
    unittest.main()
