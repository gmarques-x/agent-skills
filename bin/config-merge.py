#!/usr/bin/env python3
"""Non-destructive JSON and Markdown marked-block config merger for agent-skills.

Stdlib-only (Python 3.9+). Safely converts legacy whole-file symlinks into
regular files via atomic replacement so sibling repositories are never mutated.
"""

from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import re
import sys
import tempfile
from typing import Any


def _atomic_write(target: Path, text: str) -> None:
    """Atomically write text to target, replacing symlinks without mutating their old targets."""
    target.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{target.name}.", suffix=".tmp", dir=str(target.parent))
    tmp_path = Path(tmp_name)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            fh.write(text)
        os.replace(tmp_path, target)
    except Exception:
        try:
            tmp_path.unlink(missing_ok=True)
        except OSError:
            pass
        raise


def _read_existing_text(target: Path) -> str | None:
    """Return existing text from target, or None if missing or a broken symlink."""
    if target.is_symlink():
        if not target.exists():
            return None
        return target.read_text(encoding="utf-8")
    if not target.exists():
        return None
    return target.read_text(encoding="utf-8")


def _load_json_dict(target: Path) -> dict[str, Any]:
    raw = _read_existing_text(target)
    if raw is None or not raw.strip():
        return {}
    try:
        data = json.loads(raw)
    except json.JSONDecodeError as exc:
        raise ValueError(f"Invalid JSON in {target}: {exc}") from exc
    if not isinstance(data, dict):
        raise ValueError(f"Expected JSON object in {target}, got {type(data).__name__}")
    return data


def _dump_json(data: dict[str, Any]) -> str:
    return json.dumps(data, indent=2, ensure_ascii=False) + "\n"


def cmd_json_upsert(args: argparse.Namespace) -> int:
    target = Path(args.target)
    source = Path(args.source)
    src_data = _load_json_dict(source)
    dst_data = _load_json_dict(target)

    if args.key:
        dst_data[args.key] = src_data[args.key] if args.key in src_data else src_data
    else:
        for k, v in src_data.items():
            dst_data[k] = v

    _atomic_write(target, _dump_json(dst_data))
    return 0


def cmd_json_remove(args: argparse.Namespace) -> int:
    target = Path(args.target)
    if not target.exists() and not target.is_symlink():
        return 0
    if target.is_symlink() and not target.exists():
        return 0

    dst_data = _load_json_dict(target)
    if args.key not in dst_data:
        return 0

    del dst_data[args.key]
    _atomic_write(target, _dump_json(dst_data))
    return 0


def _hook_entry_matches(entry: Any, needle: str) -> bool:
    if not isinstance(entry, dict):
        return False
    cmd = entry.get("command")
    if isinstance(cmd, str) and needle in cmd:
        return True
    nested = entry.get("hooks")
    if isinstance(nested, list):
        for sub in nested:
            if isinstance(sub, dict):
                sub_cmd = sub.get("command")
                if isinstance(sub_cmd, str) and needle in sub_cmd:
                    return True
    return False


def cmd_claude_hooks_upsert(args: argparse.Namespace) -> int:
    target = Path(args.target)
    source = Path(args.source)
    src_data = _load_json_dict(source)
    dst_data = _load_json_dict(target)

    src_hooks = src_data.get("hooks", src_data)
    if not isinstance(src_hooks, dict):
        raise ValueError(f"Expected 'hooks' object in {source}")

    dst_hooks = dst_data.get("hooks")
    if dst_hooks is None:
        dst_hooks = {}
        dst_data["hooks"] = dst_hooks
    elif not isinstance(dst_hooks, dict):
        raise ValueError(f"Expected 'hooks' to be an object in {target}")

    for event, entries in src_hooks.items():
        if not isinstance(entries, list):
            raise ValueError(f"Expected list for hook event {event!r} in {source}")
        existing = dst_hooks.get(event, [])
        if not isinstance(existing, list):
            existing = []
        kept = [item for item in existing if not _hook_entry_matches(item, args.match)]
        dst_hooks[event] = kept + list(entries)

    _atomic_write(target, _dump_json(dst_data))
    return 0


def cmd_claude_hooks_remove(args: argparse.Namespace) -> int:
    target = Path(args.target)
    if not target.exists() and not target.is_symlink():
        return 0
    if target.is_symlink() and not target.exists():
        return 0

    dst_data = _load_json_dict(target)
    dst_hooks = dst_data.get("hooks")
    if not isinstance(dst_hooks, dict):
        return 0

    changed = False
    for event in list(dst_hooks.keys()):
        entries = dst_hooks.get(event)
        if not isinstance(entries, list):
            continue
        kept = [item for item in entries if not _hook_entry_matches(item, args.match)]
        if len(kept) != len(entries):
            changed = True
            if kept:
                dst_hooks[event] = kept
            else:
                del dst_hooks[event]

    if not changed:
        return 0

    if not dst_hooks:
        del dst_data["hooks"]

    _atomic_write(target, _dump_json(dst_data))
    return 0


def _strip_frontmatter(text: str) -> str:
    if text.startswith("---\n") or text.startswith("---\r\n"):
        match = re.match(r"^---\r?\n.*?\r?\n---\r?\n?", text, flags=re.DOTALL)
        if match:
            return text[match.end():].lstrip("\r\n")
    return text


def _block_pattern(block_id: str) -> re.Pattern[str]:
    begin = re.escape(f"<!-- BEGIN:{block_id} -->")
    end = re.escape(f"<!-- END:{block_id} -->")
    return re.compile(rf"{begin}.*?{end}", flags=re.DOTALL)


def cmd_md_block_upsert(args: argparse.Namespace) -> int:
    target = Path(args.target)
    if args.content_file:
        body = Path(args.content_file).read_text(encoding="utf-8")
    else:
        body = args.content or ""

    if args.strip_frontmatter:
        body = _strip_frontmatter(body)

    body = body.strip("\r\n")
    begin_marker = f"<!-- BEGIN:{args.id} -->"
    end_marker = f"<!-- END:{args.id} -->"
    block = f"{begin_marker}\n{body}\n{end_marker}"

    existing = _read_existing_text(target)
    if existing is None or not existing.strip():
        updated = block + "\n"
    else:
        pattern = _block_pattern(args.id)
        if pattern.search(existing):
            updated = pattern.sub(lambda _m: block, existing, count=1)
            if not updated.endswith("\n"):
                updated += "\n"
        else:
            updated = existing.rstrip("\r\n") + "\n\n" + block + "\n"

    _atomic_write(target, updated)
    return 0


def cmd_md_block_remove(args: argparse.Namespace) -> int:
    target = Path(args.target)
    existing = _read_existing_text(target)
    if existing is None:
        return 0

    pattern = _block_pattern(args.id)
    if not pattern.search(existing):
        return 0

    # Remove the block and collapse excess blank lines around the removal site.
    updated = pattern.sub("", existing)
    updated = re.sub(r"\n{3,}", "\n\n", updated).strip("\r\n")
    if updated:
        updated += "\n"
    _atomic_write(target, updated)
    return 0


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description="Non-destructive JSON & Markdown config merger")
    sub = parser.add_subparsers(dest="command", required=True)

    p_ju = sub.add_parser("json-upsert", help="Upsert top-level key(s) from source JSON into target JSON")
    p_ju.add_argument("--target", required=True)
    p_ju.add_argument("--source", required=True)
    p_ju.add_argument("--key", default="", help="Optional top-level key to upsert")
    p_ju.set_defaults(func=cmd_json_upsert)

    p_jr = sub.add_parser("json-remove", help="Remove a top-level key from target JSON")
    p_jr.add_argument("--target", required=True)
    p_jr.add_argument("--key", required=True)
    p_jr.set_defaults(func=cmd_json_remove)

    p_cu = sub.add_parser("claude-hooks-upsert", help="Merge hook entries into Claude settings.json")
    p_cu.add_argument("--target", required=True)
    p_cu.add_argument("--source", required=True)
    p_cu.add_argument("--match", required=True, help="Substring identifying owned hook commands")
    p_cu.set_defaults(func=cmd_claude_hooks_upsert)

    p_cr = sub.add_parser("claude-hooks-remove", help="Remove owned hook entries from Claude settings.json")
    p_cr.add_argument("--target", required=True)
    p_cr.add_argument("--match", required=True, help="Substring identifying owned hook commands")
    p_cr.set_defaults(func=cmd_claude_hooks_remove)

    p_mu = sub.add_parser("md-block-upsert", help="Idempotently upsert a marked block in a Markdown file")
    p_mu.add_argument("--target", required=True)
    p_mu.add_argument("--id", required=True, help="Block identifier (e.g. agent-skills)")
    group = p_mu.add_mutually_exclusive_group(required=True)
    group.add_argument("--content-file", help="Path to Markdown file for block body")
    group.add_argument("--content", help="Inline Markdown content for block body")
    p_mu.add_argument("--strip-frontmatter", action="store_true", help="Strip YAML frontmatter from content")
    p_mu.set_defaults(func=cmd_md_block_upsert)

    p_mr = sub.add_parser("md-block-remove", help="Remove a marked block from a Markdown file")
    p_mr.add_argument("--target", required=True)
    p_mr.add_argument("--id", required=True, help="Block identifier (e.g. agent-skills)")
    p_mr.set_defaults(func=cmd_md_block_remove)

    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    try:
        return args.func(args)
    except Exception as exc:
        print(f"config-merge: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
