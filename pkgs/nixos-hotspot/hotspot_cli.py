"""Unprivileged user CLI for controlling nixos-hotspotd."""

from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from hotspot_common import (  # noqa: E402
    DEFAULT_SOCKET_PATH,
    ValidationError,
    build_status,
    ensure_runtime_config,
    merge_and_validate_config,
    save_runtime_config,
    send_daemon_request,
    update_runtime_config,
)


def _print_json(obj: dict) -> None:
    print(json.dumps(obj, indent=2))


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="nixos-hotspot",
        description="Manage the concurrent P2P-GO Hotspot controller.",
    )
    parser.add_argument(
        "command",
        choices=(
            "start",
            "stop",
            "toggle",
            "status",
            "capabilities",
            "clients",
            "set-auto-off",
            "get-config",
            "set-config",
            "apply",
        ),
        help="Hotspot action to perform.",
    )
    parser.add_argument(
        "value",
        nargs="?",
        help="Action argument (on|off for set-auto-off).",
    )
    args = parser.parse_args(argv)

    socket_path = os.environ.get("NIXOS_HOTSPOT_SOCKET", DEFAULT_SOCKET_PATH)

    try:
        if args.command == "set-auto-off":
            if args.value not in ("on", "off"):
                print("nixos-hotspot: set-auto-off requires 'on' or 'off'", file=sys.stderr)
                return 1
            auto_off_enabled = args.value == "on"
            cfg = update_runtime_config({"autoOffEnabled": auto_off_enabled})
        else:
            if args.value is not None:
                print(f"nixos-hotspot: unexpected argument {args.value!r} for {args.command}", file=sys.stderr)
                return 1
            cfg = ensure_runtime_config()
    except (ValidationError, OSError, json.JSONDecodeError) as exc:
        print(f"nixos-hotspot: config error: {exc}", file=sys.stderr)
        return 1

    if args.command == "get-config":
        _print_json(cfg)
        return 0

    if args.command in ("set-config", "apply"):
        raw_stdin = sys.stdin.read()
        if not raw_stdin.strip():
            print("nixos-hotspot: expected JSON config payload on stdin", file=sys.stderr)
            return 1
        try:
            patch = json.loads(raw_stdin)
            new_cfg = merge_and_validate_config(cfg, patch)
        except (ValidationError, json.JSONDecodeError) as exc:
            print(f"nixos-hotspot: validation error: {exc}", file=sys.stderr)
            return 1
        payload: dict = {"action": "apply", "config": new_cfg}
    else:
        new_cfg = None
        payload = {"action": args.command}
        if args.command in ("start", "toggle", "status", "clients", "set-auto-off"):
            payload["config"] = cfg
        if args.command == "set-auto-off":
            payload["autoOffEnabled"] = cfg["autoOffEnabled"]

    try:
        resp = send_daemon_request(socket_path, payload)
    except (FileNotFoundError, ConnectionRefusedError, OSError) as exc:
        err_msg = f"cannot reach nixos-hotspotd at {socket_path}: {exc}"
        if args.command in ("status", "set-auto-off"):
            print(f"nixos-hotspot: warning: {err_msg}", file=sys.stderr)
            _print_json(build_status(state="off", config=cfg, error=err_msg))
            return 0
        if args.command == "clients":
            print(f"nixos-hotspot: warning: {err_msg}", file=sys.stderr)
            _print_json(
                {
                    "clients": [],
                    "clientCount": 0,
                    "maxClients": cfg["maxClients"],
                    "idleSecondsRemaining": None,
                    "error": err_msg,
                }
            )
            return 0
        print(f"nixos-hotspot: {err_msg}", file=sys.stderr)
        return 1

    if args.command == "capabilities":
        if not resp.get("ok"):
            print(f"nixos-hotspot: {resp.get('error', 'unknown error')}", file=sys.stderr)
            return 1
        _print_json(resp["capabilities"])
        return 0

    if args.command == "clients":
        if not resp.get("ok"):
            print(f"nixos-hotspot: {resp.get('error', 'unknown error')}", file=sys.stderr)
            return 1
        _print_json(
            {
                "clients": resp.get("clients", []),
                "clientCount": resp.get("clientCount", 0),
                "maxClients": resp.get("maxClients", cfg["maxClients"]),
                "idleSecondsRemaining": resp.get("idleSecondsRemaining"),
            }
        )
        return 0

    if args.command in ("set-config", "apply") and resp.get("ok") and new_cfg is not None:
        try:
            save_runtime_config(new_cfg)
        except (ValidationError, OSError) as exc:
            print(f"nixos-hotspot: failed to save config: {exc}", file=sys.stderr)
            return 1

    status = resp.get("status")
    if status is not None:
        _print_json(status)
    elif not resp.get("ok"):
        _print_json(build_status(state="error", config=cfg, error=resp.get("error", "unknown error")))

    if not resp.get("ok"):
        if resp.get("error"):
            print(f"nixos-hotspot: {resp['error']}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
