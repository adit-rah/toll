"""python3 .github/scripts/test_xcode_cloud.py: who a release may reach."""

import importlib.util
import pathlib

spec = importlib.util.spec_from_file_location("xc", pathlib.Path(__file__).with_name("xcode-cloud.py"))
xc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(xc)


def group(internal=True, public_link=False, testers=1):
    return {"internal": internal, "public_link": public_link, "testers": testers}


assert xc.founders_only([group()]) == []
assert xc.founders_only([group(), group(), group(internal=False, testers=0)]) == []
assert xc.founders_only([])
assert xc.founders_only([group(testers=0)])
assert xc.founders_only([group(testers=3)])
assert xc.founders_only([group(testers=2), group(testers=1)])
assert xc.founders_only([group(), group(internal=False)])
assert xc.founders_only([group(), group(testers=0, public_link=True)])
print("ok: only founders")


def workflow(audience="INTERNAL_ONLY", pattern="v", **changes):
    return {"name": "w", "isEnabled": True,
            "tagStartCondition": {"source": {"isAllMatch": False, "patterns": [{"pattern": pattern, "isPrefix": True}]}},
            "actions": [{"actionType": "BUILD"}, {"actionType": "ARCHIVE", "buildDistributionAudience": audience}],
            **changes}


assert xc.store_eligible([workflow()]) == []
assert xc.store_eligible([workflow(), workflow("APP_STORE_ELIGIBLE", "store-v")]) == []
assert xc.store_eligible([workflow("APP_STORE_ELIGIBLE")])
assert xc.store_eligible([workflow(None)])
assert xc.store_eligible([workflow(), workflow("APP_STORE_ELIGIBLE", "s")])
assert xc.store_eligible([workflow(), workflow("APP_STORE_ELIGIBLE", "store-v", branchStartCondition={"a": 1})])
assert xc.store_eligible([workflow(), workflow("APP_STORE_ELIGIBLE", tagStartCondition={"source": {"isAllMatch": True}})])
assert xc.store_eligible([])
assert xc.store_eligible([workflow(isEnabled=False)])
assert xc.store_eligible([workflow("APP_STORE_ELIGIBLE", isEnabled=False), workflow()]) == []
print("ok: unfinished builds stay internal")

import json  # noqa: E402

import crash_report  # noqa: E402

# Made up. Everything marked PRIVATE, and every id, must be left out.
PLAIN = """Incident Identifier: 11111111-2222-3333-4444-555555555555
Distributor ID:      com.apple.TestFlight
Hardware Model:      iPhone17,1
Process:             Toll [1234]
Path:                /private/var/containers/Bundle/Application/AAAAAAAA-2222-3333-4444-555555555555/Toll.app/Toll
Identifier:          com.advan.toll
Version:             0.3.8 (57)
AppStoreTools:       17A1
Beta Identifier:     private.person@example.com
Date/Time:           2026-12-01 23:11:12.1234 +0100
OS Version:          iPhone OS 26.1 (23B85)

Exception Type:  EXC_CRASH (SIGKILL)
Exception Codes: 0x0000000000000000, 0x0000000000000000
Termination Reason: FRONTBOARD 2343432205 
<RBSTerminateContext| domain:10 code:0x8BADF00D explanation:scene-create watchdog transgression: app<com.advan.toll(BBBBBBBB-2222-3333-4444-555555555555)>:1234 exhausted real (wall clock) time allowance of 19.93 seconds
ProcessVisibility: Foreground
PRIVATE note
>
Triggered by Thread:  0

Application Specific Information:
TollCore/Engine.swift:12: Fatal error: Index out of range
PRIVATE: name of a friend

Kernel Triage:
PRIVATE

Thread 0 name:   PRIVATE queue
Thread 0 Crashed:
0   libsystem_kernel.dylib        \t0x00000001e5f1ccd4 mach_msg2_trap + 8
1   Toll                          \t0x0000000102a3bc10 closure #1 in Engine.apply(_:to:) + 88 (Engine.swift:40)
2   Toll                          \t0x0000000102a3bc10 /var/mobile/PRIVATE + 4

Thread 1:
0   PRIVATE                       \t0x0000000102a3bc10 PRIVATE + 88

Thread 0 crashed with ARM Thread State (64-bit):
    x0: 0x00000000000000ff   x1: 0x0000000000000000

Binary Images:
0x102a00000 - 0x102ffffff Toll arm64 <cccccccccccccccccccccccccccccccc> /private/var/PRIVATE/Toll
"""
said = "\n".join(crash_report.safe(PLAIN))
for expected in ["process Toll, build 57, iOS 26.1 (23B85), iPhone17,1", "EXC_CRASH (SIGKILL)", "FRONTBOARD",
                 "code 0x8badf00d", "scene-create watchdog transgression", "time allowance of 19.93 seconds",
                 "Index out of range", "TollCore/Engine.swift:12", "Thread 0 (crashed):",
                 "1 Toll  closure #1 in Engine.apply(_:to:) + 88 (Engine.swift:40)", "2 left out"]:
    assert expected in said, (expected, said)


def private(text):
    return "PRIVATE" in text or crash_report.SECRET.search(text) or "2026-12" in text


assert not private(said), said
assert "Thread 1" not in said

JSON = json.dumps({"app_name": "Toll", "incident_id": "11111111-2222-3333-4444-555555555555"}) + "\n" + json.dumps({
    "procName": "TollMonitor", "modelCode": "iPhone15,2", "crashReporterKey": "PRIVATE", "userID": 501,
    "captureTime": "2026-12-01 23:11:12", "procPath": "/private/var/PRIVATE", "deviceIdentifierForVendor": "PRIVATE",
    "osVersion": {"train": "iPhone OS 26.2", "build": "23C5"}, "bundleInfo": {"CFBundleVersion": "58"},
    "exception": {"type": "EXC_BREAKPOINT", "signal": "SIGTRAP", "codes": "PRIVATE"},
    "termination": {"namespace": "SIGNAL", "code": 5, "indicator": "Trace/BPT trap: 5", "byProc": "PRIVATE"},
    "asi": {"libswiftCore.dylib": ["Lock/Store.swift:9: Fatal error: PRIVATE"]},
    "faultingThread": 1, "usedImages": [{"name": "Toll", "path": "/private/PRIVATE", "uuid": "PRIVATE"}],
    "threads": [{"name": "PRIVATE", "frames": [{"imageIndex": 0, "imageOffset": 12}]},
                {"triggered": True, "queue": "PRIVATE", "threadState": {"x": "PRIVATE"},
                 "frames": [{"imageIndex": 0, "imageOffset": 9, "symbol": "Store.read()", "symbolLocation": 4,
                             "sourceFile": "Store.swift", "sourceLine": 9}]}]})
said = "\n".join(crash_report.safe(JSON))
for expected in ["process TollMonitor, build 58, iOS 26.2 (23C5), iPhone15,2", "EXC_BREAKPOINT (SIGTRAP)",
                 "SIGNAL", "Trace/BPT trap: 5", "Lock/Store.swift:9", "Thread 1 (crashed):",
                 "0 Toll  Store.read() + 4 (Store.swift:9)", "Thread 0:", "0 Toll  + 12"]:
    assert expected in said, (expected, said)
assert not private(said), said

said = "\n".join(crash_report.diagnostics({"productData": [{"signatureId": "PRIVATE", "diagnosticLogs": [{
    "diagnosticMetaData": {"event": "hang", "osVersion": "iPhone OS 26.1 (23B85)", "deviceType": "iPhone17_1",
                           "eventDetail": "PRIVATE"},
    "callStackTree": [{"callStacks": [{"callStackRootFrames": [{
        "binaryName": "Toll", "symbolName": "main", "offsetIntoSymbol": "4", "rawFrame": "PRIVATE",
        "subFrames": [{"binaryName": "Toll", "symbolName": "Engine.wake()", "offsetIntoSymbol": "8",
                       "fileName": "Engine.swift", "lineNumber": "3", "isBlameFrame": True}]}]}]}]}]}]}))
assert "hang, iOS 26.1 (23B85), iPhone17,1" in said and "1 Toll  Engine.wake() + 8 (Engine.swift:3)  <- blamed" in said
assert not private(said), said
for junk in ["", "{", "{}", "PRIVATE", "Thread 0 Crashed:\nPRIVATE"]:
    assert not private("\n".join(crash_report.safe(junk)))
print("ok: a crash log is cut down to what may be public")
