#!/usr/bin/env python3
"""Turns what `perf script` wrote into one page of flame graphs, all on the same scale.

    ios/scripts/flame.py out.html "Before=62=before.txt" "After=10=after.txt"

Each part is a title, the milliseconds one look takes, and the file. Only the app's own functions are
shown. What a look spends reading the lock's file is marked.
"""
import collections, html, re, sys

ROOT = "AppHost.snapshot()"
OURS = re.compile(
    r"^(AppHost|DooredPlan|Planner|Moment|WidgetDayKeeper|WidgetDay|OneLook|LockRun|PhoneLock|LockFiles"
    r"|LockBook|KeptStore|Offers|Review|Week|Usual|Days|Someone|SimLock|Conductor)\b")
FILE = re.compile(r"^(LockFiles|LockBook|PhoneLock)\b")


def stacks(path):
    """Counts of each stack, outermost first, folded or as perf wrote it."""
    found, stack = collections.Counter(), []
    for line in open(path, errors="replace"):
        folded = re.match(r"^(\S.*;.*) (\d+)$", line)
        if folded:
            found[tuple(folded[1].split(";"))] += int(folded[2])
            continue
        frame = re.match(r"\s+[0-9a-f]+ (.*?)(\+0x[0-9a-f]+)? \(", line)
        if frame:
            stack.append(frame[1])
        elif not line.strip() and stack:
            found[tuple(reversed(stack))] += 1
            stack = []
    return found


def tree(path):
    root = {"name": ROOT, "n": 0, "kids": {}}
    for stack, count in stacks(path).items():
        if ROOT not in stack:
            continue
        at = root
        at["n"] += count
        for frame in stack[stack.index(ROOT) + 1:]:
            name = frame.replace("static ", "").replace("specialized ", "")
            name = re.sub(r"<.*?>|\(.*?\)", "", name)
            if not OURS.match(name) or name == at["name"] or name == "AppHost.look":
                continue
            at = at["kids"].setdefault(name, {"name": name, "n": 0, "kids": {}})
            at["n"] += count
            if FILE.match(name):
                at["name"] = name
                break
    return root


def bars(node, left, depth, scale, rows):
    rows.append((node, left, depth, node["n"] * scale))
    for kid in sorted(node["kids"].values(), key=lambda k: -k["n"]):
        bars(kid, left, depth + 1, scale, rows)
        left += kid["n"] * scale


def main():
    out, parts = sys.argv[1], [part.split("=", 2) for part in sys.argv[2:]]
    most = max(float(ms) for _, ms, _ in parts)
    page, tables = [], []
    for title, ms, path in parts:
        root, rows = tree(path), []
        bars(root, 0, 0, float(ms) / max(1, root["n"]), rows)
        rows = [r for r in rows if r[3] / most > 0.002]
        deep = max(r[2] for r in rows) + 1
        cells = "".join(
            f'<div class="bar{" file" if FILE.match(n["name"]) else ""}" tabindex="0" '
            f'data-tip="{html.escape(n["name"])}: {took:.1f} ms" '
            f'style="left:{100 * left / most:.3f}%;width:calc({100 * took / most:.3f}% - 2px);'
            f'top:{depth * 26}px">{html.escape(n["name"]) if took / most > 0.07 else ""}</div>'
            for n, left, depth, took in rows)
        page.append(
            f"<h2>{html.escape(title)}<span>{float(ms):.0f} ms</span></h2>"
            f'<div class="flame" style="height:{deep * 26}px">{cells}</div>')
        sums = collections.Counter()
        for n, _, _, took in rows:
            sums[n["name"]] += took
        tables.append(
            f"<h3>{html.escape(title)}</h3><table><tr><th>Function</th><th>ms</th></tr>"
            + "".join(f"<tr><td>{html.escape(k)}</td><td>{v:.1f}</td></tr>" for k, v in sums.most_common(12))
            + "</table>")
    open(out, "w").write(PAGE.replace("{bars}", "".join(page)).replace("{tables}", "".join(tables)))


PAGE = """<!DOCTYPE html><html lang="en"><meta charset="utf-8"><title>What the app does when you tap</title>
<meta name="viewport" content="width=device-width,initial-scale=1"><style>
:root{--surface:#fff;--ink:#191919;--soft:#666;--other:#dedede;--file:#257de0;--on:#fff}
@media(prefers-color-scheme:dark){:root{--surface:#191919;--ink:#efefef;--soft:#9c9c9c;--other:#383838;--file:#338ced}}
body{margin:0 auto;max-width:1100px;padding:24px 16px;background:var(--surface);color:var(--ink);font:15px/1.45 system-ui,sans-serif}
h1{font-size:24px;margin:0 0 4px}p{color:var(--soft);margin:0 0 12px;max-width:70ch}
h2{font-size:16px;margin:28px 0 8px}h2 span{color:var(--soft);font-weight:400;margin-left:8px}h3{font-size:14px}
.flame{position:relative}.bar{position:absolute;height:24px;box-sizing:border-box;padding:0 6px;border-radius:3px;overflow:hidden;white-space:nowrap;text-overflow:ellipsis;font:12px/24px system-ui,sans-serif;background:var(--other);min-width:1px}
.bar:empty{padding:0}.bar.file{background:var(--file);color:var(--on)}.bar:hover,.bar:focus{outline:2px solid var(--ink)}
.key{display:flex;gap:16px;color:var(--soft);font-size:13px}.key i{display:inline-block;width:12px;height:12px;border-radius:3px;margin-right:6px;background:var(--other);vertical-align:-1px}.key .f{background:var(--file)}
#tip{position:fixed;display:none;background:var(--ink);color:var(--surface);padding:4px 8px;border-radius:4px;font-size:13px;pointer-events:none}
table{border-collapse:collapse;font-size:13px}td,th{text-align:left;padding:3px 16px 3px 0}td:last-child{font-variant-numeric:tabular-nums}details{margin-top:28px}
</style><h1>What the app does when you tap</h1>
<p>At every tap the app looks at how things stand, several times over. This is one of those looks. Each bar is a piece of work, as wide as the time it takes. The bars under it are what it spent that time on. Every graph has the same scale. A smooth screen has 8 ms for each frame.</p>
<div class="key"><span><i class="f"></i>Reading the lock’s file</span><span><i></i>Everything else</span></div>
{bars}<details><summary>As a table</summary>{tables}</details><div id="tip"></div><script>
const tip=document.getElementById('tip');for(const bar of document.querySelectorAll('.bar')){
bar.addEventListener('pointermove',e=>{tip.textContent=bar.dataset.tip;tip.style.display='block';tip.style.left=Math.min(e.clientX+12,innerWidth-tip.offsetWidth-8)+'px';tip.style.top=e.clientY+16+'px'});
bar.addEventListener('focus',()=>{const b=bar.getBoundingClientRect();tip.textContent=bar.dataset.tip;tip.style.display='block';tip.style.left=b.left+'px';tip.style.top=b.bottom+6+'px'});
for(const away of['pointerleave','blur'])bar.addEventListener(away,()=>tip.style.display='none')}
</script></html>"""

if __name__ == "__main__":
    main()
