"""Check the real Claude bridge and Codex MCP connection without a model call."""
from contextlib import contextmanager
import json
import os
from pathlib import Path
import queue
import subprocess
import sys
import tempfile
import threading
import time
import tomllib
import urllib.error
import urllib.request
import uuid

STORE = Path("/config/ai-memory")
TOKEN_FILE = STORE / "auth-tokens/default"
MCP_URL = "http://127.0.0.1:49374/mcp"


def redact(text):
    return text.replace(TOKEN_FILE.read_text().strip(), "[redacted]")


@contextmanager
def client(command, env):
    replies = queue.Queue()
    with tempfile.TemporaryFile(mode="w+t") as errors:
        process = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                   stderr=errors, env=env, text=True)

        def read():
            for line in process.stdout:
                replies.put(line)
            replies.put(None)

        threading.Thread(target=read, daemon=True).start()

        def send(method, params=None, number=None):
            message = {"jsonrpc": "2.0", "method": method}
            if params is not None:
                message["params"] = params
            if number is not None:
                message["id"] = number
            process.stdin.write(json.dumps(message) + "\n")
            process.stdin.flush()
            if number is None:
                return None
            deadline = time.monotonic() + 30
            while True:
                line = replies.get(timeout=max(0, deadline - time.monotonic()))
                if line is None:
                    raise RuntimeError(f"{command[0]} exited before replying to {method}")
                reply = json.loads(line)
                if reply.get("id") == number:
                    if "error" in reply:
                        raise RuntimeError(redact(f"{command[0]} refused {method}: {reply['error']}"))
                    return reply["result"]

        try:
            yield send
        except Exception:
            errors.seek(0)
            # A failing client may include request data in its diagnostics.
            diagnostic = redact(errors.read()[-4000:])
            print(diagnostic, end="", file=sys.stderr)
            raise
        finally:
            process.stdin.close()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()


def require_authentication():
    request = urllib.request.Request(
        MCP_URL,
        data=b'{"jsonrpc":"2.0","method":"initialize","id":1,"params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"probe","version":"1"}}}',
        headers={"Content-Type": "application/json", "Accept": "application/json, text/event-stream"},
    )
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    try:
        with opener.open(request, timeout=5):
            pass
    except urllib.error.HTTPError as error:
        if error.code in (401, 403):
            return
        raise RuntimeError(f"unexpected response to anonymous MCP request: {error.code}") from error
    raise RuntimeError("the ai-memory MCP server accepted an anonymous request")


def check_claude(env):
    config_dir = Path(env.get("CLAUDE_CONFIG_DIR", "/config/.claude"))
    registration = json.loads((config_dir / ".claude.json").read_text())["mcpServers"]["ai-memory"]
    command = [registration["command"], *registration["args"]]
    if not command[1:] or command[1] != "mcp-bridge":
        raise RuntimeError("Claude was not configured to use the ai-memory bridge")
    with client(command, dict(env, CLAUDE_CODE_SESSION_ID=str(uuid.uuid4()))) as send:
        send("initialize", {"protocolVersion": "2025-03-26", "capabilities": {},
                            "clientInfo": {"name": "claude-bridge-probe", "version": "1"}}, 1)
        send("notifications/initialized")
        status = send("tools/call", {"name": "memory_status", "arguments": {}}, 2)
        if status.get("isError") or not status.get("content"):
            raise RuntimeError("Claude's registered bridge did not get a memory_status result")


def check_codex(env):
    with client(["codex", "app-server", "--listen", "stdio://"], env) as send:
        send("initialize", {"clientInfo": {"name": "jvsl_probe", "version": "1"}}, 1)
        send("initialized")
        result = send("mcpServerStatus/list", {"serverName": "ai-memory"}, 2)
        matching = [server for server in result["data"] if server["name"] == "ai-memory"]
        if len(matching) != 1 or "memory_status" not in matching[0]["tools"]:
            raise RuntimeError("Codex's MCP connection did not list the memory_status tool")
        # Debt c4s: while codex is up, no process carries the token in its
        # command line or its environment, readable from /proc by anything
        # else running as the user, and inherited by every command codex runs.
        secret = TOKEN_FILE.read_bytes().strip()
        for name, what in (("cmdline", "a process argument"), ("environ", "a process environment")):
            for path in Path("/proc").glob(f"[0-9]*/{name}"):
                try:
                    if secret in path.read_bytes():
                        raise RuntimeError(f"the ai-memory credential is visible in {what}: {path}")
                except (FileNotFoundError, PermissionError, ProcessLookupError):
                    pass


def check_codex_registration():
    """Debt c4s: codex reaches ai-memory through the bridge, which reads the
    token file itself, and its entry names no variable to carry it."""
    config = Path(os.environ.get("CODEX_HOME", "/config/.codex")) / "config.toml"
    entry = tomllib.loads(config.read_text())["mcp_servers"]["ai-memory"]
    if entry.get("command") != "ai-memory" or entry.get("args", [None])[0] != "mcp-bridge":
        raise RuntimeError(f"Codex was not configured to use the ai-memory bridge: {sorted(entry)}")
    for key in ("url", "bearer_token_env_var", "http_headers", "env"):
        if key in entry:
            raise RuntimeError(f"Codex's ai-memory entry still carries {key}")


if not TOKEN_FILE.read_bytes().strip():
    raise RuntimeError("the migrated store has no authentication token")
environment = os.environ.copy()
environment.pop("AI_MEMORY_AUTH_TOKEN", None)
require_authentication()
check_claude(environment)
check_codex_registration()
check_codex(environment)
print("ai-memory rejected anonymous MCP and answered the Claude bridge and Codex's, and no process carried its token")
