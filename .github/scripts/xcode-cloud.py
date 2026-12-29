#!/usr/bin/env python3
"""Xcode Cloud and TestFlight, read through the App Store Connect API (docs/releasing.md). It lives
outside ios/ so changing it never makes a release.

  xcode-cloud.py watch [TAG]    wait for TAG's Xcode Cloud run, report its errors, then TestFlight's
  xcode-cloud.py rebuild TAG    start a new Xcode Cloud run for TAG, then watch it
  xcode-cloud.py seen           what Apple last saw of the repository: tags, workflows, runs
  xcode-cloud.py audience       exit 1 unless founders are the only people TestFlight gives builds to
  xcode-cloud.py internal       warn if, with unfinished parts in the app, a build could be submitted by hand
  xcode-cloud.py store          the in-app purchase's state, price, territories and review metadata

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


def git(*words: str) -> str:
    return subprocess.run(["git", *words], capture_output=True, text=True, check=True).stdout.strip()


def newest_run(runs: list[dict], refs: list[dict], tag: str, commit: str) -> dict | None:
    """The newest run of the tag, or of `main` at the tag's own commit."""
    names = {r["id"]: r["attributes"].get("name") for r in refs if r["type"] == "scmGitReferences"}

    def is_mine(run: dict) -> bool:
        name = names.get((run["relationships"].get("sourceBranchOrTag", {}).get("data") or {}).get("id"))
        sha = (run["attributes"].get("sourceCommit") or {}).get("commitSha")
        return name == tag or (name == "main" and bool(commit) and sha == commit)

    return max(filter(is_mine, runs), key=lambda r: r["attributes"]["number"], default=None)


def run_for(ci: str, tag: str) -> dict | None:
    runs, refs = every(f"/v1/ciProducts/{ci}/buildRuns?include=sourceBranchOrTag&limit=200")
    return newest_run(runs, refs, tag, git("rev-list", "-n1", tag))


def is_mains_newest(tag: str) -> bool:
    git("fetch", "--quiet", "origin", "main")
    return git("rev-list", "-n1", tag) == git("rev-parse", "FETCH_HEAD")


def named(refs: list[dict], name: str, kind: str) -> dict | None:
    return next((r for r in refs if r["attributes"].get("name") == name
                 and r["attributes"].get("kind") == kind and not r["attributes"].get("isDeleted")), None)


def rebuild(ci: str, tag: str) -> None:
    """Apple now and then never hears of a tag. The same commit is then built from `main`, and
    ci_post_clone.sh finds the tag's version by itself."""
    workflows, _ = every(f"/v1/ciProducts/{ci}/workflows?limit=200")
    for workflow in workflows:
        repo = call(f"/v1/ciWorkflows/{workflow['id']}/repository")["data"]["id"]
        refs, _ = every(f"/v1/scmRepositories/{repo}/gitReferences?limit=200")
        ref = named(refs, tag, "TAG")
        if ref is None and is_mains_newest(tag):
            ref = named(refs, "main", "BRANCH")
        if ref is None:
            continue
        body = {"data": {"type": "ciBuildRuns", "relationships": {
            "workflow": {"data": {"type": "ciWorkflows", "id": workflow["id"]}},
            "sourceBranchOrTag": {"data": {"type": "scmGitReferences", "id": ref["id"]}}}}}
        number = call("/v1/ciBuildRuns", body)["data"]["attributes"]["number"]
        say(f"Started Xcode Cloud build {number} of `{tag}` from `{ref['attributes']['name']}` in workflow “{workflow['attributes']['name']}”.")
        return
    sys.exit(f"No Xcode Cloud workflow's repository has the tag {tag} yet, and main has moved on.")


def seen(ci: str) -> int:
    """Whether Apple still hears from GitHub. A tag that's missing here can't be built."""
    workflows, _ = every(f"/v1/ciProducts/{ci}/workflows?limit=200")
    for workflow in workflows:
        about = workflow["attributes"]
        say(f"Workflow “{about['name']}”: enabled {about.get('isEnabled')}, "
            f"locked {about.get('isLockedForEditing')}, changed {about.get('lastModifiedDate')}, "
            f"starts on tags {bool(about.get('tagStartCondition'))}")
        repo = call(f"/v1/ciWorkflows/{workflow['id']}/repository")["data"]
        say(f"Repository: last read by Apple {repo['attributes'].get('lastAccessedDate')}")
        refs, _ = every(f"/v1/scmRepositories/{repo['id']}/gitReferences?limit=200")
        tags = {r["attributes"]["name"] for r in refs
                if r["attributes"].get("kind") == "TAG" and not r["attributes"].get("isDeleted")}
        numbers = sorted((tuple(map(int, t[1:].split("."))) for t in tags
                          if t[1:].replace(".", "").isdigit()), reverse=True)
        say("Newest tags it knows: " + ", ".join("v" + ".".join(map(str, n)) for n in numbers[:5]))
    runs, _ = every(f"/v1/ciProducts/{ci}/buildRuns?limit=200")
    for run in sorted(runs, key=lambda r: r["attributes"]["number"], reverse=True)[:5]:
        about = run["attributes"]
        say(f"Build {about['number']}: made {about.get('createdDate')}, "
            f"{about.get('executionProgress')} {about.get('completionStatus') or ''}")
    return 0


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


def main() -> int:
    verb = sys.argv[1] if len(sys.argv) > 1 else "watch"
    if verb == "audience":
        apps = call(f"/v1/apps?filter[bundleId]={BUNDLE_ID}")["data"]
        return audience(apps[0]["id"]) if apps else 1
    if verb == "store":
        apps = call(f"/v1/apps?filter[bundleId]={BUNDLE_ID}")["data"]
        return store(apps[0]["id"]) if apps else 1
    tag = sys.argv[2] if len(sys.argv) > 2 else None if verb == "internal" else subprocess.run(
        ["git", "describe", "--tags", "--abbrev=0", "--match", "v*", "HEAD"],
        capture_output=True, text=True, check=True).stdout.strip()
    app, ci = product()
    if verb == "internal":
        return internal(ci)
    if verb == "seen":
        return seen(ci)
    if verb == "rebuild":
        if audience(app):  # a new build reaches testers like a release does
            return 1
        internal(ci)
        rebuild(ci, tag)
    begun = time.time()
    deadline = begun + 75 * 60
    run, asked = None, verb == "rebuild"
    while time.time() < deadline:
        run = run_for(ci, tag)
        # A build starts within a minute of its tag. After 8, Apple didn't hear of it.
        if not run and not asked and time.time() - begun > 8 * 60:
            asked = True
            say(f"Nothing started for `{tag}` in 8 minutes, so it's asked for.")
            rebuild(ci, tag)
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
