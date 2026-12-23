#!/usr/bin/env python3
"""印出每條線目前的 context token 數，每行「線名 token數」。

用法：line_context.py <線名>...
      line_context.py --session <session id>   只印一個數字：那個 session 目前的 context
線名是開線時 `claude -n <線名>` 給的名字，transcript 第 2 行的 customTitle 會記下它。
只找本機最近 24 小時改過的 transcript；同名取最新的一份。找不到的線不印。
token 數取最後一次 API 回應的 input（含快取讀寫），也就是下一輪要重讀的量。
那一輪呼叫過 advisor 時，頂層 usage 是前後兩段主模型的加總（約兩倍），所以改取 iterations 裡最後一段主模型的用量。
"""
import glob
import json
import os
import sys
import time

TAIL_BYTES = 4 * 1024 * 1024


def title(path):
    with open(path, errors="ignore") as fh:
        for _, line in zip(range(5), fh):
            if '"customTitle"' in line:
                try:
                    return json.loads(line).get("customTitle")
                except ValueError:
                    return None
    return None


def last_context(path):
    with open(path, "rb") as fh:
        fh.seek(max(0, os.path.getsize(path) - TAIL_BYTES))
        lines = fh.read().decode("utf-8", "ignore").splitlines()
    for line in reversed(lines):
        if '"usage"' not in line:
            continue
        try:
            usage = (json.loads(line).get("message") or {}).get("usage")
        except ValueError:
            continue
        if usage:
            own = [i for i in usage.get("iterations") or [] if i.get("type") == "message"]
            usage = own[-1] if own else usage
            return sum(usage.get(k) or 0 for k in
                       ("input_tokens", "cache_read_input_tokens", "cache_creation_input_tokens"))
    return None


def main(names):
    cutoff = time.time() - 86400
    latest = {}
    for path in glob.glob(os.path.expanduser("~/.claude/projects/*/*.jsonl")):
        mtime = os.path.getmtime(path)
        if mtime < cutoff:
            continue
        name = title(path)
        if name in names and mtime > latest.get(name, (0, ""))[0]:
            latest[name] = (mtime, path)
    for name, (_, path) in sorted(latest.items()):
        tokens = last_context(path)
        if tokens is not None:
            print(name, tokens)


def session(sid):
    for path in glob.glob(os.path.expanduser(f"~/.claude/projects/*/{sid}.jsonl")):
        tokens = last_context(path)
        if tokens is not None:
            print(tokens)
        return


if __name__ == "__main__":
    if sys.argv[1:2] == ["--session"] and len(sys.argv) == 3:
        session(sys.argv[2])
    else:
        main(set(sys.argv[1:]))
