"""
Record a README demo GIF of a pkgnet report.

Usage: python record.py <report.html> <out_dir>

Writes numbered PNG frames plus delays.txt (centiseconds per frame) into
<out_dir>. A separate step composites them into a GIF with ImageMagick.
"""
import json
import os
import sys
import time

from playwright.sync_api import sync_playwright

REPORT = os.path.abspath(sys.argv[1])
OUT = sys.argv[2]
W, H = 1100, 800

os.makedirs(OUT, exist_ok=True)
frames = []


def snap(page, delay_cs, kind):
    idx = len(frames)
    path = os.path.join(OUT, "f_%04d.png" % idx)
    page.screenshot(path=path)
    frames.append({"path": path, "delay": int(delay_cs), "kind": kind})


def hold(page, seconds, kind="browser"):
    snap(page, seconds * 100, kind)


def live(page, seconds, fps=8, kind="browser"):
    """Capture in real time, e.g. while a network layout settles."""
    end = time.time() + seconds
    while time.time() < end:
        t0 = time.time()
        snap(page, 100 / fps, kind)
        rest = (1 / fps) - (time.time() - t0)
        if rest > 0:
            page.wait_for_timeout(rest * 1000)


# ---------------------------------------------------------------- terminal

TERM_HTML = """
<html><body style="margin:0;background:#1c2030;color:#e6e6e6;
font:17px/1.45 Menlo,Monaco,monospace;padding:14px 18px;box-sizing:border-box;
height:100%%;white-space:pre-wrap;word-break:break-all">
<div id="t"></div></body></html>
"""


def term_render(page, lines, cursor=True):
    html = "\n".join(lines)
    if cursor:
        html += "<span style='background:#e6e6e6'>&nbsp;</span>"
    page.evaluate("h => document.getElementById('t').innerHTML = h", html)


def record_terminal(page):
    page.set_content(TERM_HTML)
    done = []
    hold_lines = lambda extra: done + [extra]

    term_render(page, ["&gt; "])
    hold(page, 0.8, "term")
    for cmd in ["library(pkgnet)", "CreatePackageReport('data.table')"]:
        for i in range(1, len(cmd) + 1):
            term_render(page, hold_lines("&gt; " + cmd[:i]))
            snap(page, 7, "term")
        hold(page, 0.5, "term")
        done.append("&gt; " + cmd)
    term_render(page, done, cursor=False)
    hold(page, 1.2, "term")
    done.append(
        "INFO [2026-12-01 22:06:34] Done creating package report! It is "
        "available at /var/folders/xx/T/Rtmp4a9QkL/data.table1c2f6e0a3b.html"
    )
    term_render(page, done + ["&gt; "])
    hold(page, 1.5, "term")


# ---------------------------------------------------------------- browser

CURSOR_JS = """
() => {
  if (document.getElementById('demoCursor')) return;
  const c = document.createElement('div');
  c.id = 'demoCursor';
  c.innerHTML = `<svg width="22" height="30" viewBox="0 0 22 30">
    <path d="M2 2 L2 24 L8 18.5 L12 28 L16 26.3 L12 17 L20 17 Z"
      fill="black" stroke="white" stroke-width="1.6" stroke-linejoin="round"/></svg>`;
  c.style.cssText = 'position:fixed;left:640px;top:400px;z-index:2147483647;' +
    'pointer-events:none;filter:drop-shadow(0 1px 1px rgba(0,0,0,.35))';
  document.body.appendChild(c);
}
"""

state = {"x": 640.0, "y": 400.0}


def cursor_to(page, x, y, steps=8):
    x0, y0 = state["x"], state["y"]
    for i in range(1, steps + 1):
        t = i / steps
        t = t * t * (3 - 2 * t)
        cx, cy = x0 + (x - x0) * t, y0 + (y - y0) * t
        page.evaluate(
            "([x,y]) => { const c=document.getElementById('demoCursor');"
            " c.style.left=x+'px'; c.style.top=y+'px'; }", [cx, cy])
        snap(page, 5, "browser")
    state["x"], state["y"] = x, y


def center_of(page, selector):
    box = page.locator(selector).first.bounding_box()
    return box["x"] + box["width"] / 2, box["y"] + box["height"] / 2


def move_to(page, selector, steps=8):
    x, y = center_of(page, selector)
    cursor_to(page, x, y, steps)


def scroll_by(page, dy, steps=10):
    for i in range(steps):
        page.evaluate("d => window.scrollBy(0, d)", dy / steps)
        snap(page, 5, "browser")


def scroll_to_el(page, selector, offset=90, steps=10):
    top = page.evaluate(
        "([s,o]) => document.querySelector(s).getBoundingClientRect().top - o",
        [selector, offset])
    scroll_by(page, top, steps)


def click_tab(page, name):
    sel = "ul.nav a:has-text('%s')" % name
    move_to(page, sel)
    hold(page, 0.2)
    page.click(sel)
    page.evaluate("() => { document.activeElement.blur(); window.scrollTo(0, 0); }")


MENU_JS = """
([sel, items, active]) => {
  let m = document.getElementById('demoMenu');
  if (!m) {
    m = document.createElement('div');
    m.id = 'demoMenu';
    document.body.appendChild(m);
  }
  const r = document.querySelector(sel).getBoundingClientRect();
  m.style.cssText = 'position:fixed;z-index:2147483646;background:#fff;' +
    'border:1px solid #c8c8c8;border-radius:5px;padding:4px 0;' +
    'box-shadow:0 6px 18px rgba(0,0,0,.25);font:13px -apple-system,Helvetica,Arial;' +
    'left:' + r.left + 'px;top:' + (r.bottom + 2) + 'px;min-width:' + r.width + 'px';
  m.innerHTML = items.map((t, i) =>
    '<div style="padding:2px 14px;white-space:nowrap;' +
    (i === active ? 'background:#2f6fde;color:#fff' : 'color:#222') + '">' +
    t + '</div>').join('');
  const row = m.children[Math.max(active, 0)].getBoundingClientRect();
  return [row.left + 40, row.top + row.height / 2];
}
"""


def close_menu(page):
    page.evaluate("() => { const m=document.getElementById('demoMenu'); if (m) m.remove(); }")


def pick_from_select(page, sel, target_value, window=18):
    """Fake an open native <select> (headless Chrome can't screenshot the
    real popup), scroll through it, and pick target_value."""
    options = page.evaluate(
        "s => [...document.querySelector(s).options].map(o => [o.value, o.text])", sel)
    texts = [t for _, t in options]
    target = [v for v, _ in options].index(target_value)

    move_to(page, sel)
    hold(page, 0.2)
    if len(texts) <= window:
        starts = [0]
    else:
        last = max(0, min(target - window // 2, len(texts) - window))
        n = 10
        starts = [int(last * i / n) for i in range(n + 1)]
    for k, start in enumerate(starts):
        items = texts[start:start + window]
        active = 0 if k < len(starts) - 1 else -1
        x, y = page.evaluate(MENU_JS, [sel, items, active])
        if k == 0:
            hold(page, 0.4)
        else:
            snap(page, 6, "browser")
    start = starts[-1]
    items = texts[start:start + window]
    rel = target - start
    path = list(range(0, rel + 1, max(1, rel // 5))) + [rel] if rel > 0 else [0]
    for a in path:
        x, y = page.evaluate(MENU_JS, [sel, items, a])
        cursor_to(page, x, y, steps=2)
    hold(page, 0.4)
    close_menu(page)
    page.select_option(sel, value=target_value)


def record_browser(page):
    page.goto("file://" + REPORT, wait_until="domcontentloaded")
    page.wait_for_timeout(4000)
    page.evaluate(CURSOR_JS)
    hold(page, 1.5)

    # Package Summary
    scroll_by(page, 260, 12)
    hold(page, 1.0)
    scroll_by(page, -260, 8)

    # Dependency Network
    dep = "#dependency-network"
    click_tab(page, "Dependency Network")
    live(page, 0.8)
    scroll_to_el(page, dep + " select[id^=nodeSelect]", offset=70, steps=8)
    live(page, 0.8)
    pick_from_select(page, dep + " select[id^=nodeSelect]", "data.table")
    live(page, 1.5)
    scroll_to_el(page, dep + " .datatables", offset=150, steps=12)
    hold(page, 1.8)
    page.evaluate("window.scrollTo(0, 0)")
    page.select_option(dep + " select[id^=nodeSelect]", value="")

    # Function Network
    fn = "#function-network"
    click_tab(page, "Function Network")
    live(page, 0.8)
    scroll_to_el(page, fn + " select[id^=nodeSelect]", offset=70, steps=8)
    live(page, 1.2)
    pick_from_select(page, fn + " select[id^=nodeSelect]", "merge.data.table")
    live(page, 2.0)
    scroll_to_el(page, fn + " .datatables", offset=110, steps=14)
    hold(page, 1.2)
    scroll_by(page, 500, 14)
    hold(page, 1.2)
    page.evaluate("window.scrollTo(0, 0)")
    page.select_option(fn + " select[id^=nodeSelect]", value="")
    page.wait_for_timeout(500)

    # New in v0.7.0: "Size by" dropdown
    click_tab(page, "Dependency Network")
    scroll_to_el(page, dep + " select[id^=nodeSelect]", offset=70, steps=8)
    hold(page, 0.8)
    pick_from_select(page, dep + " select[id^=nodeSizeSelect]", "numRecursiveRevDeps")
    live(page, 0.8)
    hold(page, 1.8)

    click_tab(page, "Function Network")
    scroll_to_el(page, fn + " select[id^=nodeSelect]", offset=70, steps=8)
    hold(page, 0.6)
    page.evaluate(
        """() => {
          const w = HTMLWidgets.find('#function-network .visNetwork');
          const n = w.network;
          const pos = Object.values(n.getPositions());
          const xs = pos.map(p => p.x).sort((a, b) => a - b);
          const ys = pos.map(p => p.y).sort((a, b) => a - b);
          const mid = a => a[Math.floor(a.length / 2)];
          n.moveTo({position: {x: mid(xs), y: mid(ys)},
                    scale: n.getScale() * 3.2, animation: false});
        }""")
    hold(page, 0.8)
    pick_from_select(page, fn + " select[id^=nodeSizeSelect]", "inDegree")
    live(page, 0.8)
    hold(page, 2.0)
    pick_from_select(page, fn + " select[id^=nodeSizeSelect]", "betweenness")
    live(page, 0.8)
    hold(page, 3.5)


with sync_playwright() as p:
    browser = p.chromium.launch(channel="chrome", timeout=30000)
    page = browser.new_page(viewport={"width": W, "height": H},
                            device_scale_factor=1)
    record_terminal(page)
    record_browser(page)
    browser.close()

with open(os.path.join(OUT, "frames.json"), "w") as f:
    json.dump(frames, f)
print("frames:", len(frames))
