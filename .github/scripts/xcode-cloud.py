#!/usr/bin/env python3
"""Xcode Cloud and TestFlight, read through the App Store Connect API (docs/releasing.md). It lives
outside ios/ so changing it never makes a release.

  xcode-cloud.py watch [TAG]    wait for TAG's Xcode Cloud run, report its errors, then TestFlight's
  xcode-cloud.py rebuild TAG    start a new Xcode Cloud run for TAG, then watch it
  xcode-cloud.py audience       exit 1 unless founders are the only people TestFlight gives builds to
  xcode-cloud.py internal       warn if, with unfinished parts in the app, a build could be submitted by hand
  xcode-cloud.py store          the in-app purchase's state, price, territories and review metadata
  xcode-cloud.py crashes [FROM] what Apple holds on crashes, hangs and slow launches since version FROM
                                (0.3.0), cut down to what may be public (crash_report.py)

The key comes from ASC_ISSUER_ID, ASC_KEY_ID and ASC_PRIVATE_KEY (the .p8's text). Standard library and
the openssl command only, so the whole of what touches the key can be read here. Writes a Markdown
summary to $GITHUB_STEP_SUMMARY and failed actions' log bundles under xcode-cloud-logs/.
"""

import base64
import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request

import crash_report

API = "https://api.appstoreconnect.apple.com"
BUNDLE_ID = os.environ.get("ASC_BUNDLE_ID", "com.advan.toll")
FOUNDERS = 2  # how many internal testers a build may go to. More people is a founder's decision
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


def call(path: str, body: dict | None = None, accept: str = "application/json") -> dict:
    if time.time() - _token["at"] > 600:
        _token.update(value=token(), at=time.time())
    url = path if path.startswith("http") else API + path
    request = urllib.request.Request(
        url, data=json.dumps(body).encode() if body else None, method="POST" if body else "GET",
        headers={"Authorization": f"Bearer {_token['value']}", "Content-Type": "application/json",
                 "Accept": accept},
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
                kind = builds["data"][0]["attributes"].get("buildAudienceType")
                if kind != "INTERNAL_ONLY" and unfinished():
                    warn(f"This build holds unfinished parts and could be submitted by hand ({kind}). Don't.")
                return state == "VALID"
        time.sleep(60)
    say(f"\n### TestFlight build {number}: not processed after 40 minutes")
    return False


def store(app: str) -> int:
    """Why a purchase might not load in TestFlight: StoreKit returns nothing for a product that is
    missing metadata, has no price, or isn't sold in the tester's territory."""
    iaps, _ = every(f"/v1/apps/{app}/inAppPurchasesV2?limit=200")
    if not iaps:
        say("No in-app purchases on this app in App Store Connect.")
        return 1
    for iap in iaps:
        a = iap["attributes"]
        say(f"\n### `{a.get('productId')}` ({a.get('inAppPurchaseType')}): {a.get('state')}")
        say(f"- Reference name: {a.get('name')}")
        locs, _ = every(f"/v2/inAppPurchases/{iap['id']}/inAppPurchaseLocalizations?limit=200")
        for loc in locs:
            l = loc["attributes"]
            say(f"- Localization {l.get('locale')}: “{l.get('name')}” / “{l.get('description')}” ({l.get('state')})")
        if not locs:
            say("- No localization (display name and description): StoreKit won't return it.")
        prices = call(f"/v2/inAppPurchases/{iap['id']}/iapPriceSchedule?include=manualPrices,baseTerritory")
        points = [x for x in prices.get("included", []) if x["type"] == "inAppPurchasePrices"]
        base = next((x["id"] for x in prices.get("included", []) if x["type"] == "territories"), None)
        say(f"- Price schedule: {len(points)} manual price(s), base territory {base}")
        if not points:
            say("- No price: StoreKit won't return it.")
        try:
            avail = call(f"/v2/inAppPurchases/{iap['id']}/inAppPurchaseAvailability")
            data = avail.get("data") or {}
            terr, _ = every(f"/v1/inAppPurchaseAvailabilities/{data['id']}/availableTerritories?limit=200") if data else ([], [])
            new = data.get("attributes", {}).get("availableInNewTerritories")
            ids = sorted(t["id"] for t in terr)
            say(f"- Sold in {len(ids)} territories (new territories: {new}){': ' + ', '.join(ids[:12]) + ('…' if len(ids) > 12 else '') if ids else ''}")
            if not ids:
                say("- Sold nowhere: StoreKit returns nothing until Availability has countries.")
        except SystemExit as error:
            say(f"- Availability: none set ({str(error)[:200]})")
        try:
            shot = call(f"/v2/inAppPurchases/{iap['id']}/appStoreReviewScreenshot")
            say(f"- Review screenshot: {'yes' if shot.get('data') else 'none'}")
        except SystemExit:
            say("- Review screenshot: none")
    return 0


def founders_only(groups: list[dict]) -> list[str]:
    """What stops a release, given each group's testers, public link and whether it is internal.
    Internal testers are members of the Apple account. Pure, so it can be tested. This repository's logs
    are public: name no group and no person."""
    problems = []
    if any(g["public_link"] for g in groups):
        problems.append("A TestFlight group has a public link switched on.")
    outside = sum(g["testers"] for g in groups if not g["internal"])
    if outside:
        problems.append(f"{outside} tester(s) are in external groups.")
    inside = sum(g["testers"] for g in groups if g["internal"])
    if inside > FOUNDERS:
        problems.append(f"Internal groups have {inside} testers, and there are {FOUNDERS} founders.")
    if not inside:
        problems.append("No internal group has a tester, so nobody would get the build.")
    return problems


def store_only(workflow: dict) -> bool:
    """Starts on `store-` tags and on nothing else by itself or by hand."""
    conditions = [k for k, v in workflow.items() if k.endswith("StartCondition") and v]
    source = (workflow.get("tagStartCondition") or {}).get("source") or {}
    patterns = source.get("patterns") or []
    return (conditions == ["tagStartCondition"] and not source.get("isAllMatch") and bool(patterns)
            and all(p["pattern"].startswith("store-") for p in patterns))


def store_eligible(workflows: list[dict]) -> list[str]:
    """What would let a founders' build reach the App Store, given the workflows' attributes. Pure, so it
    can be tested. In doubt it's a problem: an audience that isn't said counts as eligible."""
    archiving = [w for w in workflows if w.get("isEnabled") and not store_only(w)
                 and any(a.get("actionType") == "ARCHIVE" for a in w.get("actions") or [])]
    problems = [
        f"Xcode Cloud workflow “{w.get('name')}”: set its Archive action's Distribution Preparation to "
        "TestFlight (Internal Testing Only)."
        for w in archiving
        if any(a.get("buildDistributionAudience") != "INTERNAL_ONLY"
               for a in w["actions"] if a.get("actionType") == "ARCHIVE")
    ]
    if not archiving:
        problems.append("No enabled Xcode Cloud workflow with an Archive action was found.")
    return problems


def unfinished() -> bool:
    """Whether the app loads anything unfinished. Fails, rather than say no, if the check can't tell."""
    root = pathlib.Path(__file__).resolve().parents[2]
    check = subprocess.run([str(root / "ios/scripts/check-unfinished.sh"), "--source"],
                           capture_output=True, text=True)
    if check.returncode == 0:
        return False
    if "isn't finished" not in check.stdout:
        sys.exit(f"Can't tell whether the app holds anything unfinished: {check.stdout}{check.stderr}")
    return True


def warn(problem: str) -> None:
    say(f"- {problem}")
    print(f"::warning::{problem}", flush=True)


def internal(ci: str) -> int:
    """Only says so: nothing is submitted by itself, and founders' builds don't wait for a setting."""
    if not unfinished():
        return 0
    workflows = [w["attributes"] for w in every(f"/v1/ciProducts/{ci}/workflows?limit=200")[0]]
    problems = store_eligible(workflows)
    if not problems:
        say("Builds of this app are for internal testing only.")
        return 0
    say("### Don't submit this build\n")
    say("The app holds unfinished parts, and App Store Connect would accept a build of it:\n")
    for problem in problems:
        warn(problem)
    return 0


def audience(app: str) -> int:
    groups = []
    for group in every(f"/v1/apps/{app}/betaGroups?limit=200")[0]:
        a = group["attributes"]
        testers, _ = every(f"/v1/betaGroups/{group['id']}/betaTesters?limit=200&fields[betaTesters]=state")
        groups.append({"internal": bool(a.get("isInternalGroup")),
                       "public_link": bool(a.get("publicLinkEnabled")), "testers": len(testers)})
    problems = founders_only(groups)
    if not problems:
        say("Only the founders get TestFlight builds.")
        return 0
    say("### No build was released\n")
    say("TestFlight would give it to more people than the founders, or it can't be told:\n")
    for problem in problems:
        say(f"- {problem}")
        print(f"::error::{problem}", flush=True)
    say("\nFix the groups in App Store Connect, then run the release workflow by hand (docs/releasing.md).")
    return 1


def asked(path: str, accept: str = "application/json") -> dict | None:
    """The answer, or nil with only Apple's code said: the full error quotes ids, and this log is public."""
    try:
        return call(path, accept=accept)
    except SystemExit as error:
        code = re.search(r"said (\d+)", str(error))
        say(f"- App Store Connect said {code[1] if code else 'no'}")
        return None


def crashes(app: str, since: str) -> int:
    """Asks for no tester, email, comment or date, so none can be printed."""
    lowest = [int(n) for n in since.lstrip("v").split(".")]
    builds, versions = every(f"/v1/builds?filter[app]={app}&include=preReleaseVersion&limit=200"
                             "&fields[builds]=version,preReleaseVersion&fields[preReleaseVersions]=version")
    names = {v["id"]: v["attributes"]["version"] for v in versions}
    mine = {}
    for each in builds:
        parent = (each.get("relationships", {}).get("preReleaseVersion", {}).get("data") or {}).get("id")
        if [int(n) for n in re.findall(r"\d+", names.get(parent, "0"))] >= lowest:
            mine[each["id"]] = f"{names[parent]} ({each['attributes']['version']})"
    say(f"{len(mine)} builds since {'.'.join(map(str, lowest))}: {', '.join(sorted(mine.values()))}")

    shots = asked(f"/v1/apps/{app}/betaFeedbackScreenshotSubmissions?limit=200"
                  "&fields[betaFeedbackScreenshotSubmissions]=osVersion")
    say(f"Feedback with a screenshot: {len(shots['data']) if shots else '?'}")
    sent = asked(f"/v1/apps/{app}/betaFeedbackCrashSubmissions?limit=200&sort=-createdDate&include=build"
                 "&fields[betaFeedbackCrashSubmissions]=deviceModel,osVersion,build&fields[builds]=version")
    sent = sent["data"] if sent else []
    say(f"Crashes sent from TestFlight, newest first: {len(sent)}")
    for each in sent:
        a = each["attributes"]
        of = (each.get("relationships", {}).get("build", {}).get("data") or {}).get("id")
        say(f"\n### Crash in {mine.get(of, 'an older build')}, iOS {crash_report.os_version(a.get('osVersion'))}, "
            f"{crash_report.device(a.get('deviceModel'))}\n")
        log = asked(f"/v1/betaFeedbackCrashSubmissions/{each['id']}/crashLog")
        text = ((log or {}).get("data") or {}).get("attributes", {}).get("logText")
        fenced("\n".join(crash_report.safe(text)) if text else "No crash log.")

    for build, name in sorted(mine.items(), key=lambda item: item[1]):
        say(f"\n### Apple's own reports on {name}\n")
        found = asked(f"/v1/builds/{build}/diagnosticSignatures?limit=200")
        for signature in (found or {}).get("data", []):
            a = signature["attributes"]
            kind = crash_report.only(r"[A-Z_]+", a.get("diagnosticType"))
            blamed = crash_report.frame("in", str(a.get("signature"))) or "left out"
            say(f"- {kind}, weight {a.get('weight')}, {blamed}")
            logs = asked(f"/v1/diagnosticSignatures/{signature['id']}/logs?limit=1",
                         "application/vnd.apple.diagnostic-logs+json")
            fenced("\n".join(crash_report.diagnostics(logs or {})))
        say(f"- Hang, launch and disk reports: {len((found or {}).get('data', []))}")
        metrics = asked(f"/v1/builds/{build}/perfPowerMetrics?filter[metricType]=HANG,LAUNCH,TERMINATION",
                        "application/vnd.apple.xcode-metrics+json")
        for product_ in (metrics or {}).get("productData") or []:
            for category in product_.get("metricCategories") or []:
                for metric in category.get("metrics") or []:
                    for points in metric.get("datasets") or []:
                        values = [p.get("value") for p in points.get("points") or []]
                        say(f"- {crash_report.only(r'[A-Za-z]+', metric.get('identifier'))}: {values}")
    return 0


def fenced(text: str) -> None:
    say(f"```\n{text}\n```")


def main() -> int:
    verb = sys.argv[1] if len(sys.argv) > 1 else "watch"
    if verb == "audience":
        apps = call(f"/v1/apps?filter[bundleId]={BUNDLE_ID}")["data"]
        return audience(apps[0]["id"]) if apps else 1
    if verb == "store":
        apps = call(f"/v1/apps?filter[bundleId]={BUNDLE_ID}")["data"]
        return store(apps[0]["id"]) if apps else 1
    if verb == "crashes":
        apps = call(f"/v1/apps?filter[bundleId]={BUNDLE_ID}")["data"]
        return crashes(apps[0]["id"], sys.argv[2] if len(sys.argv) > 2 else "0.3.0") if apps else 1
    tag = sys.argv[2] if len(sys.argv) > 2 else None if verb == "internal" else subprocess.run(
        ["git", "describe", "--tags", "--abbrev=0", "--match", "v*", "HEAD"],
        capture_output=True, text=True, check=True).stdout.strip()
    app, ci = product()
    if verb == "internal":
        return internal(ci)
    if verb == "rebuild":
        if audience(app):  # a new build reaches testers like a release does
            return 1
        internal(ci)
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
