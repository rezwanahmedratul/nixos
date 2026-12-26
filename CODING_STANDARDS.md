# Coding Standards

Judgement calls enforced during `/code-review` (deterministic rules live in `checks/`).

## Subprocess & Contract Tests

- **Record real CLI output shapes in stubs.** When stubbing system tools (`busctl`, `iw`, `ip`, `nmcli`, etc.), derive mock JSON/text from real captured output on the host rather than hand-authoring guesses (e.g., `busctl --json=short call` wraps outputs in `data: [...]`, whereas `get-property` returns a scalar).
- **Avoid unread `stderr=subprocess.PIPE` on long-lived daemons.** Route child daemon stderr (e.g., `dnsmasq`, `hostapd`) to a `0600` log file under the runtime dir or `DEVNULL`, and check `proc.poll()` during status refreshes so mid-session exits surface as errors instead of hanging on a full 64 KB pipe buffer.

## Cross-Boundary Contracts

- **Share fixtures across Python and QML/JS tests.** When a Python/shell backend emits JSON enums or status shapes consumed by Quickshell JS helpers, store canonical sample payloads under `checks/fixtures/<feature>/` and assert them from both sides.

## Scope & Decomposition

- **Keep parallel ticket slices on disjoint modules.** Before fanning out concurrent branches, keep daemon/service logic and UI cards separated into cohesive files where practical to minimize merge conflicts.
