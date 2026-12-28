"""watch.sh 量 PM 自己的 context：170k 報收尾再清、220k 報現在清、之後每多 50k 再報。"""
import os
import subprocess
import tempfile
import unittest

WATCH = os.path.join(os.path.dirname(__file__), "..", "skills", "herdr-pm", "watch.sh")


class CheckSelf(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        # 只取函式與設定，不跑主迴圈；python3 換成印出指定 token 數的假指令
        with open(WATCH, encoding="utf-8") as f:
            self.script = f.read().split("\ntake_over\ncheck_self\n")[0]
        fake = os.path.join(self.tmp.name, "python3")
        with open(fake, "w") as f:
            f.write('#!/bin/sh\necho "$FAKE_TOKENS"\n')
        os.chmod(fake, 0o755)

    def check(self, tokens):
        env = {k: v for k, v in os.environ.items() if not k.startswith("HERDR_PM_")}
        env.update(PATH=self.tmp.name + ":" + env["PATH"], TMPDIR=self.tmp.name,
                   CLAUDE_CODE_SESSION_ID="s1", FAKE_TOKENS=str(tokens))
        r = subprocess.run(["bash", "-c", self.script + "\ncheck_self", WATCH],
                           env=env, capture_output=True, text=True)
        self.assertEqual(r.stderr, "")
        return "收尾" if "收尾再清" in r.stdout else "現在" if "現在清" in r.stdout else r.stdout

    def test_sequence(self):
        for tokens, want in [(170000, ""), (171000, "收尾"), (219000, ""), (220000, ""),
                             (221000, "現在"), (270000, ""), (271000, "現在"),
                             (40000, ""), (171000, "收尾")]:
            self.assertEqual(self.check(tokens), want, tokens)

    def test_first_report_already_over_hard(self):
        self.assertEqual(self.check(230000), "現在")
        self.assertEqual(self.check(240000), "")


if __name__ == "__main__":
    unittest.main()
