"""What may be printed of one of Apple's crash logs. Workflow logs of this repository are public, and a
crash log also names a device, a path, a process and sometimes what the person was doing. So nothing is
passed through: each line here is put together from the pieces named below, and what isn't recognised is
left out and counted. Pure, and never near the key (test_xcode_cloud.py).
"""

import json
import re

FRAMES = 60
OURS = {"Toll", "TollMonitor", "TollShieldAction", "TollShieldConfig", "TollReport"}
# The standard library's own words. Any other message is the app's, and may hold what someone saved.
SAYS = re.compile(
    r"(?:Unexpectedly found nil while (?:implicitly )?unwrapping an Optional value|Index out of range|"
    r"Duplicate keys of type '\w+' were found in a Dictionary|Array index is out of range|"
    r"Range requires lowerBound <= upperBound|Dictionary literal contains duplicate keys|"
    r"Not enough bits to represent the passed value|Division by zero|"
    r"Double value cannot be converted to Int because .{5,60}?(?=[.\n\"]|$)|"
    r"BUG IN CLIENT OF LIBDISPATCH: [\w ,()]{5,80})")
SECRET = re.compile(
    r"[\w.+-]+@[\w-]+\.\w|[0-9A-Fa-f]{8}-(?:[0-9A-Fa-f]{4}-){3}[0-9A-Fa-f]{12}|"
    r"[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}|\b[0-9A-Fa-f]{24,}\b|/(?:private|var|Users|Volumes|Library)/")


def only(pattern: str, text: object, otherwise: str = "?") -> str:
    """The whole text if it has exactly this shape."""
    text = str(text or "").strip()
    return text if re.fullmatch(pattern, text) else otherwise


def os_version(text: object) -> str:
    found = re.search(r"\b(\d{2}(?:\.\d+){0,2})\b(?: \((\w{4,9})\))?", str(text or ""))
    return found[0] if found else "?"


def device(text: object) -> str:
    # The API writes iPhone17_1 where a crash log writes iPhone17,1.
    return only(r"(?:iPhone|iPad|iPod)\d{1,2},\d{1,2}", str(text or "").replace("_", ","))


def frame(binary: str, symbol: str) -> str | None:
    """`TollCore  Engine.apply(_:to:) + 88 (Engine.swift:40)`, or nil if a piece isn't what a symbol is."""
    binary, symbol = binary.strip(), " ".join(symbol.split())
    if not re.fullmatch(r"[\w.+-]{1,60}", binary) or SECRET.search(symbol):
        return None
    return f"{binary}  {symbol[:240]}"


def termination(text: str) -> list[str]:
    """Which part of iOS ended the app, its code, and a watchdog's own words for why."""
    lines = []
    who = re.search(r"\b(FRONTBOARD|SPRINGBOARD|RUNNINGBOARD|SIGNAL|DYLD|JETSAM|CODESIGNING|LIBSYSTEM|LIBXPC|"
                    r"TCC|SWIFT|OBJC|ENDPOINTSECURITY|EXEC)\b", text)
    if who:
        lines.append(who[1])
    lines += sorted({f"code {code.lower()}" for code in re.findall(r"\b0x[0-9A-Fa-f]{5,10}\b", text)})
    lines += re.findall(r"\b[a-z-]{3,30} watchdog transgression\b", text)[:1]
    lines += re.findall(
        r"exhausted [a-z ()]{3,40}time allowance of [\d.]+ seconds|"
        r"(?:Elapsed total|Elapsed application) CPU time \(seconds\): [\d.]+[^\n<>]{0,60}?% CPU", text)[:3]
    lines += re.findall(r"Library not loaded|Symbol not found|Trace/BPT trap: \d+|Segmentation fault: \d+|"
                        r"Abort trap: \d+|Illegal instruction: \d+|Killed: \d+", text)[:1]
    return lines


def build(text: object) -> str:
    return only(r"[\d.]{1,12}", text)


def plain(text: str) -> dict:
    """The text format: headers, then a block for each thread."""
    def header(name: str) -> str:
        found = re.search(rf"^{name}:[ \t]*(.*)$", text, re.M)
        return found[1] if found else ""

    blocks, title = {}, None
    for line in text.splitlines():
        start = re.match(r"(Thread \d+(?= Crashed:|:)|Last Exception Backtrace(?=:))", line)
        if start:
            title = start[1]
            blocks[title] = []
        elif title and (found := re.match(r"\d+\s+(\S+)\s+0x[0-9a-f]+ (.+)$", line)):
            blocks[title].append((found[1], found[2]))
        elif title and not line.strip():
            title = None
    crashed = re.search(r"^Thread (\d+) Crashed:", text, re.M) or re.search(r"^Triggered by Thread:\s*(\d+)", text, re.M)
    reason = re.search(r"^Termination (?:Reason|Description):(.*?)(?=^\s*$|^Triggered by)", text, re.M | re.S)
    return {
        "process": re.sub(r" \[\d+\]$", "", header("Process")), "device": header("Hardware Model"),
        "os": header("OS Version"), "build": re.sub(r"^.*\((.*)\)$", r"\1", header("Version")),
        "exception": header("Exception Type"), "termination": reason[1] if reason else "",
        "all": text, "thread": crashed[1] if crashed else "0", "blocks": blocks,
    }


def ips(body: dict) -> dict:
    """The JSON format an iPhone writes since iOS 15."""
    images = body.get("usedImages") or []

    def frames(items: list) -> list:
        out = []
        for item in items or []:
            index = item.get("imageIndex", -1)
            name = images[index].get("name") if 0 <= index < len(images) else None
            symbol = item.get("symbol")
            where = f" ({item['sourceFile']}:{item.get('sourceLine')})" if item.get("sourceFile") else ""
            words = f"{symbol} + {item.get('symbolLocation')}{where}" if symbol else f"+ {item.get('imageOffset')}"
            out.append((name or "unknown", words))
        return out

    threads = body.get("threads") or []
    crashed = next((i for i, t in enumerate(threads) if t.get("triggered")), body.get("faultingThread", 0))
    blocks = {f"Thread {i}": frames(t.get("frames")) for i, t in enumerate(threads)}
    if body.get("lastExceptionBacktrace"):
        blocks["Last Exception Backtrace"] = frames(body["lastExceptionBacktrace"])
    exception, end = body.get("exception") or {}, body.get("termination") or {}
    code = end.get("code")
    details = [end.get("namespace"), hex(code) if isinstance(code, int) else code, end.get("indicator")]
    details += (end.get("details") or []) + (end.get("reasons") or [])
    system = body.get("osVersion") or {}
    return {
        "process": body.get("procName"), "device": body.get("modelCode"),
        "os": f"{system.get('train', '')} ({system.get('build', '')})",
        "build": (body.get("bundleInfo") or {}).get("CFBundleVersion"),
        "exception": f"{exception.get('type', '')} ({exception.get('signal', '')})",
        "termination": "\n".join(str(d) for d in details if d), "all": json.dumps(body),
        "thread": str(crashed), "blocks": blocks,
    }


def parse(text: str) -> dict:
    if text.lstrip().startswith("{"):
        first, _, rest = text.lstrip().partition("\n")
        for candidate in (rest, text):
            try:
                body = json.loads(candidate)
            except ValueError:
                continue
            if isinstance(body, dict) and "threads" in body:
                return ips(body)
    return plain(text)


def safe(text: str) -> list[str]:
    """Everything that may be said of this crash log, one line each."""
    log = parse(text)
    process = log["process"] if log["process"] in OURS else "not one of ours, or unread"
    lines = [
        f"process {process}, build {build(log['build'])}, iOS {os_version(log['os'])}, {device(log['device'])}",
        f"exception {only(r'EXC_[A-Z_]+(?: \((?:SIG[A-Z]+|[A-Z_ ]+)\))?', log['exception'])}",
        "termination " + (", ".join(termination(log["termination"])) or "?"),
    ]
    says = sorted(set(m[0] for m in SAYS.finditer(log["all"])))
    where = sorted(set(re.findall(r"\b\w{1,40}/[\w+]{1,60}\.swift:\d+(?=: Fatal error)", log["all"])))
    if says or where:
        lines.append("Swift said " + "; ".join(says + where))
    for title in ("Last Exception Backtrace", f"Thread {log['thread']}", "Thread 0"):
        found = log["blocks"].pop(title, None)
        if not found:
            continue
        lines.append(f"{title}{' (crashed)' if title.endswith(' ' + log['thread']) else ''}:")
        kept = [frame(*each) for each in found[:FRAMES]]
        lines += [f"  {i} {words or 'left out'}" for i, words in enumerate(kept)]
        if len(found) > FRAMES:
            lines.append(f"  and {len(found) - FRAMES} more")
    return lines


def diagnostics(answer: dict) -> list[str]:
    """Apple's own hang and launch reports for a build: the blamed frames, deepest last."""
    lines = []

    def walk(frames: list, depth: int) -> None:
        for each in frames or []:
            if depth < FRAMES:
                words = f"{each.get('symbolName') or '?'} + {each.get('offsetIntoSymbol') or '?'}"
                if each.get("fileName"):
                    words += f" ({each['fileName']}:{each.get('lineNumber')})"
                kept = frame(str(each.get("binaryName") or "unknown"), words)
                lines.append(f"  {depth} {kept or 'left out'}{'  <- blamed' if each.get('isBlameFrame') else ''}")
            walk(each.get("subFrames"), depth + 1)

    for product in answer.get("productData") or []:
        for log in product.get("diagnosticLogs") or []:
            about = log.get("diagnosticMetaData") or {}
            lines.append(f"{only(r'[a-z ]{3,30}', about.get('event'))}, iOS {os_version(about.get('osVersion'))}, "
                         f"{device(about.get('deviceType'))}")
            for tree in log.get("callStackTree") or []:
                for stack in tree.get("callStacks") or []:
                    walk(stack.get("callStackRootFrames"), 0)
    return lines
