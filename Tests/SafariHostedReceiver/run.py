"""Run the exact synthetic receiver in isolated app-owned WebKit contexts."""
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
HERE = Path(__file__).resolve().parent
EXACT = {"conversation-providers.js": "b104908268f53845f9f45955b7a9224baa6b5071",
         "fixture.cjs": "f034a10bc569b40315307b7055694788fbcdb429"}
CASES = [("claude","pair"), ("claude","menu"), ("gemini","pair"), ("claude","routeRoundTrip")]
PROGRAM = HERE / "exact" / "conversation-providers.js"
FIXTURE = HERE / "exact" / "fixture.cjs"
for name, expected in EXACT.items():
    raw = (HERE / "exact" / name).read_bytes()
    actual = hashlib.sha1(b"blob %d\0" % len(raw) + raw).hexdigest()
    if actual != expected: raise RuntimeError((name,actual))

def html(provider, mode):
    shell = subprocess.check_output(["node","-e",
        "process.stdout.write(require(process.argv[1]).fixture(process.argv[2],process.argv[3]))",
        str(FIXTURE),provider,mode],timeout=8).decode()
    s = FIXTURE.read_text().split("module.exports")[0]
    return (f'{shell}<script>{s}</script><script>document.body.dataset.provider={json.dumps(provider)};'
            f'document.body.dataset.mode={json.dumps(mode)};'
            f'const program=({PROGRAM.read_text()});</script><script>{(HERE/"driver.js").read_text()}</script>').encode()


def run():
    subprocess.run(["sw_vers"],check=True,timeout=5)
    with tempfile.TemporaryDirectory(prefix="riftlet-webkit-") as tmp:
        d=Path(tmp)
        runner=d/"qa"
        subprocess.run(["xcrun","swiftc","-parse-as-library",str(HERE/"WKFixture.swift"),"-o",str(runner)],check=True,timeout=60)
        checks=[]
        for provider,mode in CASES:
            path=d/"fixture.html"
            path.write_bytes(html(provider,mode))
            raw=subprocess.check_output([str(runner),str(path)],text=True,timeout=24)
            rows=[x[len("RECEIPT "):] for x in raw.splitlines() if x.startswith("RECEIPT ")]
            if len(rows)!=1: raise RuntimeError("no exact WebKit receipt")
            item=json.loads(rows[0])
            if (item["provider"],item["mode"])!=(provider,mode):raise RuntimeError("wrong fixture receipt")
            checks.append(item)
            print(json.dumps(item,ensure_ascii=True),flush=True)
    print(json.dumps({"scope":"app-owned macOS WebKit synthetic DOM; not Safari or native Riftlet",
                      "program_sha256":hashlib.sha256(PROGRAM.read_bytes()).hexdigest(),"checks":checks}))
    if not all(x["status"]=="PASS" for x in checks):raise SystemExit(1)

if __name__=="__main__":run()
