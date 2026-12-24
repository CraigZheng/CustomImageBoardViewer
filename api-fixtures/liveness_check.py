#!/usr/bin/env python3
"""Liveness + contract check for the API endpoints used by X岛 (CustomImageBoardViewer).

The app talks to a small set of public JSON endpoints (nmbxd1.com and the legacy
forum/notice hosts configured in default_configuration.json). Their responses are
captured in ./responses and described in ./manifest.json.

Default mode fetches every endpoint live and verifies:
  * the request still succeeds (2xx),
  * the body still parses as JSON,
  * the JSON structure (keys/types/array non-emptiness) is compatible with the
    saved baseline (values, counts and IDs may change),
  * endpoint-specific semantic keys exist (thread list, thread page, Replies,
    forum index with 综合版1, CDN path entries, notice shape, ...).

Entries marked critical=false (legacy hosts and rotating sample threads) only
produce warnings when they drift.

Usage:
  python3 api-fixtures/liveness_check.py                 # check live services
  python3 api-fixtures/liveness_check.py --refresh       # recapture fixtures
  python3 api-fixtures/liveness_check.py --only NAME     # one endpoint
  python3 api-fixtures/liveness_check.py --timeout 30
"""

from __future__ import annotations

import argparse
import datetime as dt
import gzip
import hashlib
import json
import os
import ssl
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DEFAULT_MANIFEST = ROOT / "manifest.json"


def build_ssl_context() -> ssl.SSLContext:
    """Use the interpreter's CA file or an explicit system bundle on Python builds whose
    OpenSSL default paths are incomplete (common with Homebrew Python on macOS)."""
    paths = ssl.get_default_verify_paths()
    candidates = (
        os.environ.get("SSL_CERT_FILE"),
        paths.cafile,
        "/etc/ssl/cert.pem",
        "/usr/local/etc/openssl@3/cert.pem",
    )
    for candidate in candidates:
        if candidate and os.path.exists(candidate):
            try:
                return ssl.create_default_context(cafile=candidate)
            except ssl.SSLError:
                continue
    return ssl.create_default_context()


def fetch(url: str, timeout: float) -> tuple[int, str, bytes]:
    request = urllib.request.Request(
        url,
        headers={
            "User-Agent": "CIV-api-liveness/1.0 (CustomImageBoardViewer contract check)",
            "Accept": "application/json, text/plain, */*",
            "Accept-Encoding": "gzip",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=timeout, context=build_ssl_context()) as response:
            raw = response.read()
            if response.headers.get("Content-Encoding", "").lower() == "gzip" or raw[:2] == b"\x1f\x8b":
                raw = gzip.decompress(raw)
            return response.status, response.headers.get("Content-Type", ""), raw
    except urllib.error.HTTPError as error:
        raw = error.read() if hasattr(error, "read") else b""
        return error.code, error.headers.get("Content-Type", "") if error.headers else "", raw


def load_json(path: Path):
    with path.open("rb") as handle:
        return json.loads(handle.read().decode("utf-8"))


def save_json(path: Path, value) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(value, ensure_ascii=False, separators=(",", ":"))
    path.write_text(text, encoding="utf-8")


def json_type(value) -> str:
    if isinstance(value, bool):
        return "boolean"
    if isinstance(value, dict):
        return "object"
    if isinstance(value, list):
        return "array"
    if isinstance(value, str):
        return "string"
    if isinstance(value, (int, float)):
        return "number"
    if value is None:
        return "null"
    return type(value).__name__


def compare_shape(baseline, live, path: str = "$") -> list[str]:
    """Compare structure, tolerating value churn and nullable baseline fields."""
    issues: list[str] = []
    if baseline is None:
        return issues  # A null baseline value can hold anything live.

    expected = json_type(baseline)
    actual = json_type(live)
    if expected != actual:
        return [f"{path}: expected {expected}, got {actual}"]

    if isinstance(baseline, dict):
        for key, expected_value in baseline.items():
            child = f"{path}.{key}"
            if key not in live:
                issues.append(f"{child}: missing key")
            else:
                issues.extend(compare_shape(expected_value, live[key], child))
    elif isinstance(baseline, list) and baseline:
        if not live:
            issues.append(f"{path}: expected a non-empty array")
        else:
            issues.extend(compare_shape(baseline[0], live[0], f"{path}[0]"))
    return issues


def require_keys(value, keys: list[str], path: str, issues: list[str]) -> None:
    if not isinstance(value, dict):
        issues.append(f"{path}: expected object")
        return
    for key in keys:
        if key not in value:
            issues.append(f"{path}.{key}: missing key")


def semantic_check(kind: str | None, live) -> list[str]:
    issues: list[str] = []
    if not kind:
        return issues

    if kind == "error_envelope":
        if not isinstance(live, dict) or live.get("success") is not False:
            issues.append("expected an error envelope with success=false")
        elif not isinstance(live.get("error"), str) or not live.get("error"):
            issues.append("$.error: expected a non-empty string")
        return issues

    # Every other semantic kind expects real data; surface API error envelopes
    # (server returns HTTP 200 for many of these).
    if isinstance(live, dict) and live.get("success") is False:
        issues.append(f"API error envelope: {live.get('error')}")
        return issues

    if kind == "forum_index":
        if not isinstance(live, list):
            return ["expected a list of forum groups"]
        found = False
        for group in live:
            for forum in (group.get("forums") or []) if isinstance(group, dict) else []:
                if isinstance(forum, dict) and str(forum.get("id")) == "4" and "综合版1" in str(forum.get("name", "")):
                    found = True
        if not found:
            issues.append("forum 综合版1 (id 4) missing from getForumList")

    elif kind == "legacy_forum_list":
        if not isinstance(live, list) or not live:
            issues.append("expected a non-empty configuration list")
        else:
            require_keys(live[0], ["configuration_name", "forums"], "$[0]", issues)

    elif kind == "thread_list":
        if not isinstance(live, list) or not live:
            issues.append("expected a non-empty thread list")
        else:
            require_keys(live[0], ["id", "fid", "ReplyCount", "content", "now", "user_hash"], "$[0]", issues)
            if str(live[0].get("id", "")) == "":
                issues.append("$[0].id: empty thread id")

    elif kind == "thread_page":
        if not isinstance(live, dict):
            issues.append("expected a thread object")
        else:
            require_keys(live, ["id", "fid", "ReplyCount", "Replies", "content"], "$", issues)
            replies = live.get("Replies")
            if not isinstance(replies, list) or not replies:
                issues.append("$.Replies: expected a non-empty reply list")
            else:
                require_keys(replies[0], ["id", "user_hash", "content", "now"], "$.Replies[0]", issues)

    elif kind == "thread_object":
        require_keys(live, ["id", "user_hash", "content", "now"], "$", issues)

    elif kind == "cdn_path":
        if not isinstance(live, list) or not live:
            issues.append("expected a non-empty CDN list")
        else:
            for index, entry in enumerate(live[:3]):
                require_keys(entry, ["url", "rate"], f"$[{index}]", issues)
                if isinstance(entry, dict) and not isinstance(entry.get("rate"), (int, float)):
                    issues.append(f"$[{index}].rate: expected number")

    elif kind == "notice":
        require_keys(live, ["content", "enable"], "$", issues)
        if isinstance(live, dict) and not isinstance(live.get("content"), str):
            issues.append("$.content: expected string")

    elif kind == "timeline_list":
        if not isinstance(live, list) or not live:
            issues.append("expected a non-empty timeline list")
        else:
            require_keys(live[0], ["id", "name", "display_name", "notice", "max_page"], "$[0]", issues)
            if isinstance(live[0], dict) and not isinstance(live[0].get("max_page"), (int, float)):
                issues.append("$[0].max_page: expected number")

    elif kind == "feed_list":
        if not isinstance(live, list):
            issues.append("expected a subscription list")
        elif live:
            require_keys(live[0], ["id", "fid", "now", "user_hash", "content"], "$[0]", issues)

    elif kind == "backup_url":
        if not isinstance(live, list) or not live:
            issues.append("expected a non-empty backup URL list")
        elif not all(isinstance(item, str) and item.startswith(("http://", "https://")) for item in live):
            issues.append("expected every backup URL to be an http(s) string")

    elif kind == "last_post_optional":
        # No cookie: null. Valid cookie: object (or [] when the account has no posts).
        if live is not None and not isinstance(live, (dict, list)):
            issues.append("expected null, an object, or an array")
        elif isinstance(live, dict):
            require_keys(live, ["id", "user_hash", "content"], "$", issues)

    return issues


def refresh_endpoint(endpoint: dict, root: Path, timeout: float) -> bool:
    name = endpoint["name"]
    try:
        status, content_type, raw = fetch(endpoint["url"], timeout)
        if not 200 <= status < 300:
            print(f"  REFRESH-FAIL {name}: HTTP {status}")
            return False
        parsed = json.loads(raw.decode("utf-8"))
    except Exception as error:  # noqa: BLE001 - report any network/decoding failure
        print(f"  REFRESH-FAIL {name}: {error}")
        return False

    response_path = root / endpoint["response_file"]
    save_json(response_path, parsed)
    payload = response_path.read_bytes()
    endpoint["status"] = status
    endpoint["content_type"] = content_type
    endpoint["bytes"] = len(payload)
    endpoint["sha256"] = hashlib.sha256(payload).hexdigest()
    endpoint["captured_at"] = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    print(f"  REFRESHED    {name}: HTTP {status}, {len(payload)} bytes")
    return True


def check_endpoint(endpoint: dict, root: Path, timeout: float) -> tuple[str, list[str]]:
    """Returns (level, details) where level is PASS, WARN or FAIL."""
    name = endpoint["name"]
    critical = bool(endpoint.get("critical", True))
    failure_level = "FAIL" if critical else "WARN"

    baseline_path = root / endpoint["response_file"]
    try:
        baseline = load_json(baseline_path)
    except Exception as error:  # noqa: BLE001
        return "FAIL", [f"baseline {endpoint['response_file']} unreadable: {error}"]

    try:
        status, _content_type, raw = fetch(endpoint["url"], timeout)
    except Exception as error:  # noqa: BLE001
        return failure_level, [f"fetch failed: {error}"]

    if not 200 <= status < 300:
        return failure_level, [f"HTTP {status}"]

    try:
        live = json.loads(raw.decode("utf-8"))
    except Exception as error:  # noqa: BLE001
        return failure_level, [f"response is not JSON: {error}"]

    details = compare_shape(baseline, live)
    details += semantic_check(endpoint.get("semantic"), live)
    if details:
        return failure_level, details
    return "PASS", [f"HTTP {status}, {len(raw)} bytes"]


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--manifest", type=Path, default=DEFAULT_MANIFEST)
    parser.add_argument("--timeout", type=float, default=25.0)
    parser.add_argument("--only", action="append", default=[], help="Check only the named endpoint (repeatable).")
    parser.add_argument("--refresh", action="store_true", help="Re-fetch endpoints and update fixtures + manifest.")
    parser.add_argument("--list", action="store_true", help="List endpoints in the manifest and exit.")
    args = parser.parse_args()

    manifest_path = args.manifest.resolve()
    root = manifest_path.parent
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    endpoints = manifest.get("endpoints", [])
    if args.only:
        wanted = set(args.only)
        endpoints = [endpoint for endpoint in endpoints if endpoint["name"] in wanted]
        missing = wanted - {endpoint["name"] for endpoint in endpoints}
        if missing:
            print(f"unknown endpoint(s): {', '.join(sorted(missing))}", file=sys.stderr)
            return 2

    if args.list:
        for endpoint in endpoints:
            flag = "critical" if endpoint.get("critical", True) else "optional"
            print(f"{endpoint['name']:<28} {flag:<8} {endpoint['url']}")
        return 0

    if args.refresh:
        print(f"Refreshing {len(endpoints)} endpoint(s) from {manifest_path.name} ...")
        changed = 0
        for endpoint in endpoints:
            if refresh_endpoint(endpoint, root, args.timeout):
                changed += 1
        if changed:
            manifest["captured_at"] = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
            manifest_path.write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
            print(f"Updated {changed} fixture(s) and manifest captured_at.")
        return 0 if changed == len(endpoints) else 1

    print(f"API liveness check — baseline captured {manifest.get('captured_at', 'unknown')}")
    print(f"manifest: {manifest_path}")
    failures = 0
    warnings = 0
    for endpoint in endpoints:
        level, details = check_endpoint(endpoint, root, args.timeout)
        if level == "FAIL":
            failures += 1
        elif level == "WARN":
            warnings += 1
        print(f"  {level:<4} {endpoint['name']:<28} {details[0] if details else ''}")
        for detail in details[1:]:
            print(f"       - {detail}")

    total = len(endpoints)
    passed = total - failures - warnings
    print(f"Summary: {passed} passed, {failures} failed, {warnings} warning(s) / {total} endpoints")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
