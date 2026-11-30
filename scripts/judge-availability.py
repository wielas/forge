#!/usr/bin/env python3
"""Classify a failed judge call; never inspect a successful model response."""
import importlib.util
import json
from pathlib import Path
import re
import sys
import time


def failure(engine, text, usage=False, now=None):
    try:
        status = json.JSONDecoder().raw_decode(text)[0].get("api_error_status")
    except (ValueError, AttributeError):
        status = None
    if status in (401, 403):
        return f"{status} auth refused"
    if status is not None and status != 429:
        return ""
    if re.search(r"\b(401|403)\b", text) and re.search(
            r"auth|unauthorized|forbidden|subscription access|HTTP|status", text, re.I):
        return f"{re.search(r'401|403', text).group()} auth refused"
    if re.search(r"not (?:logged|signed) in|please (?:log|sign) in|"
                 r"please run /login|login required|authentication required|failed to authenticate|"
                 r"oauth session expired|invalid (?:bearer )?token", text, re.I):
        return "not logged in"
    if re.search(r"binary .*not on PATH|command not found|CLI missing", text):
        return "CLI missing"
    if usage or status == 429:
        # Keep provider text for the stated reset; remove links and bound it.
        try:
            message = json.loads(text).get("result", text)
        except (ValueError, AttributeError):
            message = text
        message = re.sub(r"\(?https?://[^\s)]+\)?", "", str(message))
        message = re.sub(r"^claude usage limit \(HTTP 429\): ", "", message)
        if engine == "codex":
            # The upsell is neither an attempted engine nor a useful reset.
            stated = re.search(r"try again at .+", message, re.I)
            message = stated.group() if stated else ""
        message = " ".join(message.split())[:240]
        detail = "usage limit"
        if message:
            detail += ": " + message
        if engine == "codex":
            spec = importlib.util.spec_from_file_location(
                "quota_window", Path(__file__).with_name("quota-window.py"))
            quota = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(quota)
            reset = quota.parse_stated_reset(message, int(now or time.time()))
            if reset is not None:
                detail += f" [codex-reset-at={reset}]"
        return detail
    return ""


if __name__ == "__main__":
    print(failure(sys.argv[1], sys.stdin.read(), sys.argv[2] == "1"))
