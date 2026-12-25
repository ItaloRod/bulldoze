#!/usr/bin/env python3
"""Atomically replace a user configuration file with stdin contents."""

import os
import json
import sys
import tempfile


def main():
    if len(sys.argv) != 2:
        raise SystemExit("usage: write-config.py PATH")
    target = os.path.abspath(os.path.expanduser(sys.argv[1]))
    directory = os.path.dirname(target)
    os.makedirs(directory, mode=0o700, exist_ok=True)
    line = sys.stdin.readline()
    if not line:
        raise SystemExit("stdin must contain one JSON value")
    value = json.loads(line)
    if isinstance(value, str):
        data = value.encode("utf-8")
    else:
        data = (json.dumps(value, ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8")
    fd, temporary = tempfile.mkstemp(prefix=".bulldoze-", dir=directory)
    try:
        os.fchmod(fd, 0o600)
        with os.fdopen(fd, "wb") as output:
            output.write(data)
            output.flush()
            os.fsync(output.fileno())
        os.replace(temporary, target)
        dir_fd = os.open(directory, os.O_RDONLY | getattr(os, "O_DIRECTORY", 0))
        try:
            os.fsync(dir_fd)
        finally:
            os.close(dir_fd)
    finally:
        try:
            os.unlink(temporary)
        except FileNotFoundError:
            pass


if __name__ == "__main__":
    main()
