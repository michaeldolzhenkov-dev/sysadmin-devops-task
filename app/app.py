import json
from http.server import BaseHTTPRequestHandler, HTTPServer

class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        response = {
            "status": "ok",
            "path": self.path,
            "headers": {
                "Host": self.headers.get("Host"),
                "X-Real-IP": self.headers.get("X-Real-IP"),
                "X-Forwarded-For": self.headers.get("X-Forwarded-For"),
                "X-Forwarded-Proto": self.headers.get("X-Forwarded-Proto"),
            }
        }
        payload = json.dumps(response, indent=2).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    def log_message(self, format, *args):
        print(f"[APP] {self.address_string()} - {format % args}")

if __name__ == "__main__":
    server = HTTPServer(("0.0.0.0", 8000), Handler)
    print("Starting backend on port 8000...")
    server.serve_forever()
