"""A stand-in for Hugging Face, to test the model update. It breaks the first download of the weights in the middle.

    python3 Tests/model_server.py &
    LOIKMON_SITE=http://127.0.0.1:8753 swift test --filter ModelStoreTests
"""
import hashlib
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

WEIGHTS = bytes(range(256)) * 20_000
FILES = {"config.json": b'{"model_type": "qwen3_5"}', "tokenizer.json": b"{}", "model.safetensors": WEIGHTS}
broken, ranges = set(), []


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        path = self.path.split("?")[0]
        repository = path.split("/")[3 if path.startswith("/api/") else 1] + "/model"
        if path.endswith("/refs"):
            return self.reply(json.dumps({"tags": [{"name": n} for n in ("v2", "v10", "old", "v9")]}).encode())
        if path.startswith("/api/"):
            sha = hashlib.sha256(WEIGHTS + (b"x" if "damaged" in repository else b"")).hexdigest()
            files = [{"rfilename": n, "size": len(d), **({"lfs": {"sha256": sha}} if len(d) > 1000 else {})} for n, d in FILES.items()]
            return self.reply(json.dumps({"sha": "abcdef0123", "siblings": files}).encode())
        if path == "/ranges":
            return self.reply(json.dumps(ranges).encode())
        name, start = path.rsplit("/", 1)[1], 0
        data = FILES[name]
        if name == "config.json" and "unknown" in repository:
            data = b'{"model_type": "other___"}'[:len(data)]
        if asked := self.headers.get("Range"):
            start = int(asked.removeprefix("bytes=").rstrip("-"))
            ranges.append(start)
        self.send_response(206 if asked else 200)
        self.send_header("Content-Length", str(len(data) - start))
        self.end_headers()
        if name == "model.safetensors" and repository not in broken:
            broken.add(repository)
            self.wfile.write(data[start:3_000_000])
            self.wfile.flush()
            return self.connection.close()
        self.wfile.write(data[start:])

    def reply(self, data: bytes):
        self.send_response(200)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *_):
        pass


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", 8753), Handler).serve_forever()
