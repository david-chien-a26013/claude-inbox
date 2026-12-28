"""watch.sh 整支實跑：本機外部 agent 做完會回報、同一份清單檔只留一個監看器。

hc、inbox 換成假指令：hc 印 hc.json，inbox wait 很快回「沒有新回覆」。
"""
import json
import os
import subprocess
import tempfile
import time
import unittest

WATCH = os.environ.get("WATCH_SH") or os.path.join(
    os.path.dirname(__file__), "..", "skills", "herdr-pm", "watch.sh")


class WatchLines(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.lines = self.path("pm-lines")
        self.fake("hc", 'cat "$FAKE_DIR/hc.json"')
        self.fake("inbox", 'echo x >> "$FAKE_DIR/rounds"; sleep "${FAKE_WAIT:-0.05}"; exit 2')
        self.procs = []
        self.addCleanup(self.stop_all)

    def path(self, name):
        return os.path.join(self.tmp.name, name)

    def fake(self, name, body):
        with open(self.path(name), "w") as f:
            f.write("#!/bin/sh\n" + body + "\n")
        os.chmod(self.path(name), 0o755)

    def terminals(self, *items):
        with open(self.path("hc.new"), "w") as f:
            json.dump({"terminals": [
                dict(zip(("address", "agent", "status", "turn", "name"), i)) for i in items]}, f)
        os.replace(self.path("hc.new"), self.path("hc.json"))
        with open(self.lines, "w") as f:
            f.write("\n".join(i[0] for i in items) + "\n")

    def start(self, lines=None, **extra):
        env = {k: v for k, v in os.environ.items()
               if not k.startswith("HERDR_") and k != "CLAUDE_CODE_SESSION_ID"}
        env.update(PATH=self.tmp.name + ":" + env["PATH"], FAKE_DIR=self.tmp.name,
                   HERDR_PM_LINES=lines or self.lines, **extra)
        p = subprocess.Popen(["bash", WATCH], env=env, text=True,
                             stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        self.procs.append(p)
        return p

    def stop_all(self):
        for p in self.procs:
            if p.poll() is None:
                p.kill()
            p.communicate()

    def rounds(self):
        try:
            with open(self.path("rounds")) as f:
                return len(f.readlines())
        except FileNotFoundError:
            return 0

    def wait_rounds(self, n):
        target, end = self.rounds() + n, time.time() + 20
        while self.rounds() < target:
            self.assertLess(time.time(), end, "監看器沒在跑")
            time.sleep(0.02)

    def result(self, p):
        out, err = p.communicate(timeout=20)
        self.assertEqual(err, "")
        return out

    def assertQuiet(self, p):
        self.wait_rounds(6)
        self.assertIsNone(p.poll())

    def test_external_agent_done_is_reported(self):
        self.terminals(("t1", "antigravity", "working", 1, "agy1"))
        p = self.start()
        self.assertQuiet(p)
        self.terminals(("t1", "antigravity", "done", 1, "agy1"))
        self.assertEqual(self.result(p), "LINE:\nt1 agy1 done\n")

    def test_done_while_no_watcher_is_reported_once_per_turn(self):
        self.terminals(("t1", "cursor", "idle", 2, "grok1"))
        self.assertEqual(self.result(self.start()), "LINE:\nt1 grok1 idle\n")
        p = self.start()
        self.assertQuiet(p)
        self.terminals(("t1", "cursor", "done", 3, "grok1"))
        self.assertEqual(self.result(p), "LINE:\nt1 grok1 done\n")

    def test_short_idle_is_ignored(self):
        self.terminals(("t1", "antigravity", "idle", 1, "agy1"))
        p = self.start(FAKE_WAIT="0.5")
        self.wait_rounds(2)
        self.terminals(("t1", "antigravity", "working", 1, "agy1"))
        self.wait_rounds(4)
        self.assertIsNone(p.poll())

    def test_local_claude_and_unstarted_agent_stay_quiet(self):
        self.terminals(("t1", "claude-code", "working", 1, "c1"), ("t2", "antigravity", "idle", 0, "agy2"))
        p = self.start()
        self.assertQuiet(p)
        self.terminals(("t1", "claude-code", "done", 1, "c1"), ("t2", "antigravity", "idle", 0, "agy2"))
        self.assertQuiet(p)

    def test_remote_and_blocked_still_reported(self):
        self.terminals(("m/t1", "claude-code", "working", 1, "r1"), ("t2", "antigravity", "working", 1, "agy2"))
        p = self.start()
        self.assertQuiet(p)
        self.terminals(("m/t1", "claude-code", "done", 1, "r1"), ("t2", "antigravity", "blocked", 1, "agy2"))
        self.assertEqual(self.result(p), "LINE:\nm/t1 r1 done\nt2 agy2 blocked\n")

    def test_new_watcher_replaces_old_with_children(self):
        self.terminals(("t1", "claude-code", "working", 1, "c1"))
        old = self.start(FAKE_WAIT="30")
        self.wait_rounds(1)
        kids = subprocess.run(["pgrep", "-P", str(old.pid)], capture_output=True, text=True).stdout.split()
        self.assertTrue(kids)
        new = self.start()
        self.assertEqual(old.wait(timeout=10), -15)
        self.assertQuiet(new)
        for k in kids:
            self.assertNotEqual(subprocess.run(["ps", "-p", k], capture_output=True).returncode, 0)

    def test_other_list_and_reused_pid_are_left_alone(self):
        self.terminals(("t1", "claude-code", "working", 1, "c1"))
        other = self.start(lines=self.path("other-lines"))
        self.wait_rounds(1)
        with open(self.lines + ".watch", "w") as f:
            f.write("%d Thu Jan 1 00:00:00 1970\n" % other.pid)
        self.assertQuiet(self.start())
        self.assertIsNone(other.poll())


if __name__ == "__main__":
    unittest.main()
