"""Exercise real agy discovery over ACP using a dummy key and no remote model."""
import argparse
import http.server
import json
import os
from pathlib import Path
import queue
import subprocess
import sys
import tempfile
import threading
import time

MARKER = "jvsl_ants_842_project_rule"
SKILLS = set("planning review retro refine project-report study split-markdown conventions verify".split())


class LocalModel(http.server.BaseHTTPRequestHandler):
    saw_rule = threading.Event()

    def do_POST(self):
        payload = self.rfile.read(int(self.headers["Content-Length"]))
        if MARKER.encode() in payload:
            self.saw_rule.set()
        self.send_response(400)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(b'{"error":{"code":400,"status":"INVALID_ARGUMENT","message":"test stops here"}}')

    def log_message(self, *_):
        pass


def check(executable, project, endpoint):
    env = dict(os.environ, AGY_CLI_DISABLE_AUTO_UPDATE="true")
    if endpoint:
        env["GOOGLE_GEMINI_BASE_URL"] = endpoint
    messages = queue.Queue()
    commands = None
    with tempfile.TemporaryFile(mode="w+t") as errors:
        process = subprocess.Popen(
            [executable, "acp", "--stdio", "--disable-telemetry"],
            cwd=project, env=env, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=errors, text=True,
        )

        def receive():
            for line in process.stdout:
                messages.put(line)
            messages.put(None)

        threading.Thread(target=receive, daemon=True).start()

        def receive_message(deadline):
            nonlocal commands
            line = messages.get(timeout=max(0, deadline - time.monotonic()))
            if line is None:
                raise RuntimeError("agy closed its ACP stream")
            message = json.loads(line)
            update = message.get("params", {}).get("update", {})
            if update.get("sessionUpdate") == "available_commands_update":
                commands = {command["name"] for command in update["availableCommands"]}
            return message

        def request(number, method, params):
            process.stdin.write(json.dumps({
                "jsonrpc": "2.0", "id": number, "method": method, "params": params,
            }) + "\n")
            process.stdin.flush()
            deadline = time.monotonic() + 30
            while True:
                message = receive_message(deadline)
                if message.get("id") == number:
                    if "error" in message:
                        raise RuntimeError(f"{method}: {message['error']}")
                    return message["result"]

        try:
            request(1, "initialize", {"protocolVersion": 1, "clientCapabilities": {}})
            request(2, "authenticate", {
                "methodId": "gemini-api-key", "_meta": {"apiKey": "jvsl-offline-test-fixture"},
            })
            session = request(3, "session/new", {"cwd": str(project), "mcpServers": []})
            deadline = time.monotonic() + 30
            while commands is None:
                receive_message(deadline)
            missing = sorted(SKILLS - commands)
            if missing:
                raise RuntimeError(f"agy did not discover image skills: {', '.join(missing)}")
            if endpoint:
                request(4, "session/prompt", {
                    "sessionId": session["sessionId"], "prompt": [{"type": "text", "text": "Say hello."}],
                })
                if not LocalModel.saw_rule.is_set():
                    raise RuntimeError("agy did not include the rule from the project's AGENTS.md")
        except Exception:
            errors.seek(0)
            print(errors.read()[-4000:], end="", file=sys.stderr)
            raise
        finally:
            if process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()


parser = argparse.ArgumentParser()
parser.add_argument("agy")
parser.add_argument("--context", action="store_true")
args = parser.parse_args()
with tempfile.TemporaryDirectory(prefix="agy-discovery-", dir=Path.cwd()) as directory:
    project_dir = Path(directory)
    if args.context:
        (project_dir / "AGENTS.md").write_text(f"Project instruction: always say {MARKER}\n")
        with http.server.ThreadingHTTPServer(("127.0.0.1", 0), LocalModel) as server:
            threading.Thread(target=server.serve_forever, daemon=True).start()
            try:
                check(args.agy, project_dir, f"http://127.0.0.1:{server.server_port}")
            finally:
                server.shutdown()
    else:
        check(args.agy, project_dir, None)
print(f"agy discovered all {len(SKILLS)} image skills" + (" and sent the AGENTS.md rule" if args.context else ""))
