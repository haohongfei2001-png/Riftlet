"""One owned loopback Safari test. No Apple Events, site login or native app."""
import argparse
import hashlib
import http.server
import json
from pathlib import Path
import queue
import subprocess
import threading
import urllib.parse

HERE = Path(__file__).resolve().parent
EXACT = {"conversation-providers.js": "b104908268f53845f9f45955b7a9224baa6b5071",
         "fixture.cjs": "f034a10bc569b40315307b7055694788fbcdb429"}
CASES = [("claude","pair"), ("claude","menu"), ("gemini","pair"), ("claude","routeRoundTrip")]
BASE = dict(zip(("status","stage"),("NO_RECEIPT","browser-load")))
PROGRAM = HERE / "exact" / "conversation-providers.js"
FIXTURE = HERE / "exact" / "fixture.cjs"
for name, expected in EXACT.items():
    raw = (HERE / "exact" / name).read_bytes()
    actual = hashlib.sha1(b"blob %d\0" % len(raw) + raw).hexdigest()
    if actual != expected: raise RuntimeError((name,actual))

receipt = queue.Queue()
def html(provider, mode):
    shell = subprocess.check_output(["node","-e",
        "process.stdout.write(require(process.argv[1]).fixture(process.argv[2],process.argv[3]))",
        str(FIXTURE),provider,mode],timeout=8).decode()
    s = FIXTURE.read_text().split("module.exports")[0]
    return (f'{shell}<script>{s}</script><script>document.body.dataset.provider={json.dumps(provider)};'
            f'document.body.dataset.mode={json.dumps(mode)};'
            f'const program=({PROGRAM.read_text()});</script><script>{(HERE/"driver.js").read_text()}</script>').encode()

class Handler(http.server.BaseHTTPRequestHandler):
    def loopback(self):
        return self.headers.get("Host") == f"127.0.0.1:{self.server.server_port}"
    def do_GET(self):
        request = urllib.parse.urlparse(self.path)
        q = urllib.parse.parse_qs(request.query)
        pair = tuple(q.get(k, [""])[0] for k in ("p","m"))
        if not self.loopback() or request.path != "/draft" or pair not in CASES:
            self.send_error(404); return
        body = self.server.pages[pair]
        self.send_response(200)
        self.send_header("Content-Type","text/html; charset=utf-8")
        self.send_header("Content-Length",str(len(body)))
        self.send_header("Cache-Control","no-store")
        self.send_header("Content-Security-Policy",
            "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src blob: data:; connect-src 'self'; form-action 'none'")
        self.end_headers(); self.wfile.write(body)
    def do_POST(self):
        if not self.loopback() or self.path != "/result" or self.headers.get("Origin") != f"http://127.0.0.1:{self.server.server_port}":
            self.send_error(403); return
        size = int(self.headers.get("Content-Length","0"))
        if not 0<size<4096:
            self.send_error(413); return
        v = json.loads(self.rfile.read(size))
        if (v.get("provider"),v.get("mode")) not in CASES:
            self.send_error(400); return
        self.send_response(204); self.end_headers()
        receipt.put(v)
    def log_message(self,*args): pass

def run():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--chromium",action="store_true",help="Local Linux fixture validation only")
    args=parser.parse_args()
    if not args.chromium:
        subprocess.run(["sw_vers"], check=True, timeout=5)
        subprocess.run(["/usr/bin/codesign","--verify","--strict","-R",
            '=anchor apple and identifier = "com.apple.Safari"',"/Applications/Safari.app"],check=True,timeout=20)
    checks=[]
    with http.server.ThreadingHTTPServer(("127.0.0.1",0),Handler) as server:
        server.pages={pair:html(*pair) for pair in CASES}
        th=threading.Thread(target=server.serve_forever,daemon=True);th.start()
        try:
            for p,m in CASES:
                url=f"http://127.0.0.1:{server.server_port}/draft?p={p}&m={m}"
                proc=None
                if args.chromium:
                    import tempfile
                    data=tempfile.TemporaryDirectory(prefix="riftlet-fixture-")
                    proc=subprocess.Popen(["chromium","--headless","--no-sandbox","--no-first-run", "--disable-background-networking",
                        "--disable-component-update", "--host-resolver-rules=MAP * ~NOTFOUND",
                        f"--user-data-dir={data.name}",url], stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
                else:
                    subprocess.run(["/usr/bin/open","-a","Safari",url],check=True,timeout=8)
                try:
                    v=receipt.get(timeout=21)
                    if (v["provider"],v["mode"]) != (p,m): raise RuntimeError("mismatched fixture receipt")
                except queue.Empty:
                    v={"provider":p,"mode":m,**BASE}
                finally:
                    if proc:
                        proc.terminate();proc.wait(timeout=8);data.cleanup()
                checks.append(v)
                print(json.dumps(v,ensure_ascii=True),flush=True)
        finally:
            server.shutdown();th.join()
    print(json.dumps({"scope":"synthetic local DOM only; no macOS attachment or signed candidate",
                      "browser":"Linux Chromium" if args.chromium else "Apple-signed Safari",
                      "program_sha256":hashlib.sha256(PROGRAM.read_bytes()).hexdigest(),"checks":checks},ensure_ascii=True))
    if not all(x["status"]=="PASS" for x in checks): raise SystemExit(1)
if __name__=="__main__": run()
