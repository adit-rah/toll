#!/usr/bin/env python3
"""Xcode Cloud and TestFlight, read through the App Store Connect API (docs/releasing.md). It lives
outside ios/ so changing it never makes a release.

  xcode-cloud.py watch [TAG]    wait for TAG's Xcode Cloud run, report its errors, then TestFlight's
  xcode-cloud.py rebuild TAG    start a new Xcode Cloud run for TAG, then watch it

The key comes from ASC_ISSUER_ID, ASC_KEY_ID and ASC_PRIVATE_KEY (the .p8's text). Standard library and
the openssl command only, so the whole of what touches the key can be read here. Writes a Markdown
summary to $GITHUB_STEP_SUMMARY and failed actions' log bundles under xcode-cloud-logs/.
"""

import base64
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

API = "https://api.appstoreconnect.apple.com"
BUNDLE_ID = os.environ.get("ASC_BUNDLE_ID", "com.advan.toll")
LOGS = pathlib.Path("xcode-cloud-logs")
summary: list[str] = []


def b64(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def der_to_raw(der: bytes) -> bytes:
    """openssl signs ECDSA as DER; JWT's ES256 wants r and s as 32 bytes each."""
    assert der[0] == 0x30
    i = 2 if der[1] < 0x80 else 2 + (der[1] & 0x7F)
    out = b""
    for _ in range(2):
        assert der[i] == 0x02
        n = der[i + 1]
        out += der[i + 2 : i + 2 + n].lstrip(b"\0").rjust(32, b"\0")
        i += 2 + n
    return out


def token() -> str:
    header = {"alg": "ES256", "kid": os.environ["ASC_KEY_ID"], "typ": "JWT"}
    now = int(time.time())
    claims = {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"}
    signing = f"{b64(json.dumps(header).encode())}.{b64(json.dumps(claims).encode())}"
    with tempfile.NamedTemporaryFile("w", suffix=".p8", delete=False) as key:
        os.chmod(key.name, 0o600)
        key.write(os.environ["ASC_PRIVATE_KEY"].strip() + "\n")
    try:
        der = subprocess.run(
            ["openssl", "dgst", "-sha256", "-sign", key.name],
            input=signing.encode(), capture_output=True, check=True,
        ).stdout
    finally:
        os.unlink(key.name)
    return f"{signing}.{b64(der_to_raw(der))}"


_token = {"value": "", "at": 0.0}


def call(path: str, body: dict | None = None) -> dict:
    if time.time() - _token["at"] > 600:
        _token.update(value=token(), at=time.time())
    url = path if path.startswith("http") else API + path
    request = urllib.request.Request(
        url, data=json.dumps(body).encode() if body else None, method="POST" if body else "GET",
        headers={"Authorization": f"Bearer {_token['value']}", "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        sys.exit(f"App Store Connect said {error.code} for {path}: {error.read().decode()[:800]}")


def every(path: str) -> tuple[list[dict], list[dict]]:
    """All pages of a list, with what it included."""
    data, included, url = [], [], path
    while url:
        page = call(url)
        data += page.get("data", [])
        included += page.get("included", [])
        url = page.get("links", {}).get("next")
    return data, included


def product() -> tuple[str, str]:
    apps = call(f"/v1/apps?filter[bundleId]={BUNDLE_ID}")["data"]
    if not apps:
        sys.exit(f"No app with bundle id {BUNDLE_ID} for this key.")
    app = apps[0]["id"]
    return app, call(f"/v1/apps/{app}/ciProduct")["data"]["id"]


def run_for(ci: str, tag: str) -> dict | None:
    runs, refs = every(f"/v1/ciProducts/{ci}/buildRuns?include=sourceBranchOrTag&limit=200")
    names = {r["id"]: r["attributes"].get("name") for r in refs if r["type"] == "scmGitReferences"}
    mine = [
        r for r in runs
        if names.get((r["relationships"].get("sourceBranchOrTag", {}).get("data") or {}).get("id")) == tag
    ]
    return max(mine, key=lambda r: r["attributes"]["number"], default=None)


def rebuild(ci: str, tag: str) -> None:
    workflows, _ = every(f"/v1/ciProducts/{ci}/workflows?limit=200")
    for workflow in workflows:
        repo = call(f"/v1/ciWorkflows/{workflow['id']}/repository")["data"]["id"]
        refs, _ = every(f"/v1/scmRepositories/{repo}/gitReferences?limit=200")
        ref = next((r for r in refs if r["attributes"].get("name") == tag), None)
        if ref is None:
            continue
        body = {"data": {"type": "ciBuildRuns", "relationships": {
            "workflow": {"data": {"type": "ciWorkflows", "id": workflow["id"]}},
            "sourceBranchOrTag": {"data": {"type": "scmGitReferences", "id": ref["id"]}}}}}
        number = call("/v1/ciBuildRuns", body)["data"]["attributes"]["number"]
        say(f"Started Xcode Cloud build {number} of `{tag}` in workflow “{workflow['attributes']['name']}”.")
        return
    sys.exit(f"No Xcode Cloud workflow's repository has the tag {tag} yet.")


def say(line: str) -> None:
    print(line, flush=True)
    summary.append(line)


def report(run: dict) -> bool:
    a = run["attributes"]
    ok = a.get("completionStatus") == "SUCCEEDED"
    say(f"\n### Xcode Cloud build {a['number']}: {a.get('completionStatus')}\n")
    actions, _ = every(f"/v1/ciBuildRuns/{run['id']}/actions?limit=200")
    for action in actions:
        at = action["attributes"]
        say(f"- **{at['name']}** ({at.get('actionType')}): {at.get('completionStatus')}")
        if at.get("completionStatus") == "SUCCEEDED":
            continue
        issues, _ = every(f"/v1/ciBuildActions/{action['id']}/issues?limit=200")
        for issue in issues:
            i = issue["attributes"]
            where = (i.get("fileSource") or {}).get("path") or ""
            say(f"  - {i.get('issueType')}: {i.get('message', '').strip()} {where}".rstrip())
        artifacts, _ = every(f"/v1/ciBuildActions/{action['id']}/artifacts?limit=200")
        for artifact in artifacts:
            f = artifact["attributes"]
            if f.get("fileType") == "LOG_BUNDLE" and f.get("downloadUrl"):
                LOGS.mkdir(exist_ok=True)
                target = LOGS / f"{a['number']}-{f['fileName']}"
                urllib.request.urlretrieve(f["downloadUrl"], target)
                say(f"  - Log bundle saved as `{target.name}` (this run's artifacts).")
    return ok


def testflight(app: str, number: int) -> bool:
    for _ in range(40):
        builds = call(f"/v1/builds?filter[app]={app}&filter[version]={number}&include=buildBetaDetail")
        if builds["data"]:
            state = builds["data"][0]["attributes"].get("processingState")
            beta = next((x["attributes"] for x in builds.get("included", []) if x["type"] == "buildBetaDetails"), {})
            if state != "PROCESSING":
                say(f"\n### TestFlight build {number}: {state}, internal testing {beta.get('internalBuildState')}")
                return state == "VALID"
        time.sleep(60)
    say(f"\n### TestFlight build {number}: not processed after 40 minutes")
    return False


def main() -> int:
    verb = sys.argv[1] if len(sys.argv) > 1 else "watch"
    tag = sys.argv[2] if len(sys.argv) > 2 else subprocess.run(
        ["git", "describe", "--tags", "--abbrev=0", "--match", "v*", "HEAD"],
        capture_output=True, text=True, check=True).stdout.strip()
    app, ci = product()
    if verb == "rebuild":
        rebuild(ci, tag)
    deadline = time.time() + 75 * 60
    run = None
    while time.time() < deadline:
        run = run_for(ci, tag)
        if run and run["attributes"].get("executionProgress") == "COMPLETE":
            break
        time.sleep(60)
    if not run:
        say(f"No Xcode Cloud build of `{tag}` started within 75 minutes. Check the workflow's start conditions.")
        return 1
    if run["attributes"].get("executionProgress") != "COMPLETE":
        say(f"Xcode Cloud build {run['attributes']['number']} of `{tag}` is still running after 75 minutes.")
        return 1
    ok = report(run) and testflight(app, run["attributes"]["number"])
    return 0 if ok else 1


if __name__ == "__main__":
    try:
        code = main()
    finally:
        if os.environ.get("GITHUB_STEP_SUMMARY") and summary:
            with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as out:
                out.write("\n".join(summary) + "\n")
    sys.exit(code)
