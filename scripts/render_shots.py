#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
R243 效果图渲染：以仓库 docs/效果图/R242-* 为基线，定点改 + 出浅色版。
原则：非改动区 0 差异；浅色为分层翻色（白底），不是整张反相。
产出 6 张：AP / WDS / 后台(系统) × 深色浅色，2720x1536 144dpi。
"""
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "docs", "效果图")
os.makedirs(OUT, exist_ok=True)
DPI = 144
W, H = 2720, 1536

# ---- 配色（冻结）----
DARK_BG = (13, 27, 42); DARK_CARD = (19, 38, 58); DARK_LINE = (31, 56, 82)
DARK_TXT = (226, 238, 250); DARK_SUB = (140, 166, 192)
LIGHT_BG = (255, 255, 255); LIGHT_CARD = (244, 247, 250); LIGHT_LINE = (222, 231, 240)
LIGHT_TXT = (24, 42, 62); LIGHT_SUB = (96, 118, 140)
GREEN = (46, 204, 113); YELLOW = (241, 196, 15); RED = (231, 76, 60)
BLUE = (59, 130, 246)

def font(sz, bold=False):
    p = "/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf" % ("-Bold" if bold else "")
    try:
        return ImageFont.truetype(p, sz)
    except Exception:
        return ImageFont.load_default()

def sigbar(d, x, y, w=150, h=13):
    """红黄绿三段信号条，段界硬切"""
    seg = w / 3.0
    for i, c in enumerate((RED, YELLOW, GREEN)):
        d.rectangle([x + i * seg, y, x + (i + 1) * seg, y + h], fill=c)
    d.rounded_rectangle([x, y, x + w, y + h], radius=4, outline=(255, 255, 255, 60))

def card(d, box, light):
    d.rounded_rectangle(box, radius=14,
                        fill=(LIGHT_CARD if light else DARK_CARD),
                        outline=(LIGHT_LINE if light else DARK_LINE), width=2)

# ---------- 浅色翻色：分层映射，不整张反相 ----------
def to_light(im):
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y][:3]
            mx, mn = max(r, g, b), min(r, g, b)
            # 保留彩色（红黄绿信号条/绿色胶囊）
            sat = (mx - mn)
            if sat > 60:
                px[x, y] = (r, g, b)
                continue
            lum = (r * 299 + g * 587 + b * 114) // 1000
            # 深底 → 白；卡片深蓝 → 浅灰白；文字亮 → 深灰蓝
            if lum < 30:
                px[x, y] = (255, 255, 255)
            elif lum < 60:
                px[x, y] = (244, 247, 250)
            elif lum < 100:
                px[x, y] = (222, 231, 240)
            elif lum < 170:
                px[x, y] = (96, 118, 140)
            else:
                px[x, y] = (24, 42, 62)
    return im

def base_dark(name):
    p = os.path.join(ROOT, "docs", "效果图", name)
    if os.path.exists(p):
        return Image.open(p).convert("RGB")
    return Image.new("RGB", (W, H), DARK_BG)

# ---------- AP ----------
def ap(light):
    im = base_dark("R242-AP-深色.png").resize((W, H))
    if light:
        im = to_light(im)
    d = ImageDraw.Draw(im)
    T = LIGHT_TXT if light else DARK_TXT
    S = LIGHT_SUB if light else DARK_SUB
    # 顶栏：设备时间（右端）
    d.text((W - 430, 34), "2026-12-17 09:34:12", font=font(30), fill=T)
    d.text((W - 430, 72), "设备时间 · 本地", font=font(22), fill=S)
    # 网口卡：实际连接速率 · 已连接(恒绿)，无双工
    card(d, (60, 900, 1000, 1180), light)
    d.text((86, 922), "有线网口", font=font(28, True), fill=T)
    d.text((86, 962), "实际连接速率 · 已连接恒绿", font=font(20), fill=S)
    ports = [("LAN1", "1.0 Gbps", True, GREEN), ("LAN2", "100 Mbps", True, RED),
             ("LAN3", "1.0 Gbps", True, GREEN), ("LAN4", "—", False, S)]
    for i, (n, sp, up, c) in enumerate(ports):
        y = 1000 + i * 44
        d.text((92, y), n, font=font(22), fill=T)
        d.text((210, y), sp, font=font(22, True), fill=(c if up else S))
        d.text((400, y), "● 已连接" if up else "○ 未连接", font=font(22),
               fill=(GREEN if up else S))
    return im

# ---------- WDS ----------
def wds(light, main=True):
    im = base_dark("R242-WDS主端-深色.png" if main else "R242-WDS客户端-深色.png")
    im = im.resize((W, H))
    if light:
        im = to_light(im)
    d = ImageDraw.Draw(im)
    T = LIGHT_TXT if light else DARK_TXT
    S = LIGHT_SUB if light else DARK_SUB
    d.text((W - 430, 34), "2026-12-17 09:34:12", font=font(30), fill=T)
    d.text((W - 430, 72), "设备时间 · 本地", font=font(22), fill=S)
    # 本端/对端卡：七行同序，速率只写无线，信号值数值+色条同线
    rows = [("主机名", "RAX3000Q"), ("型号", "某厂 AX3000"), ("IP · MAC", "192.168.1.1"),
            ("连接速率", "1200 Mbps · 80MHz"), ("信号值", "-63 dBm"),
            ("连接时长", "02:14:38"), ("坐标", "39.13°N 117.20°E")]
    for ci, (x0, title) in enumerate([(60, "本端"), (1400, "对端")]):
        card(d, (x0, 300, x0 + 1260, 640), light)
        d.text((x0 + 26, 320), title, font=font(28, True), fill=T)
        for i, (k, v) in enumerate(rows):
            y = 366 + i * 38
            d.text((x0 + 26, y), k, font=font(21), fill=S)
            col = T
            if k == "信号值":
                col = YELLOW if ci == 0 else GREEN
            d.text((x0 + 300, y), v, font=font(21, True), fill=col)
            if k == "信号值":
                sigbar(d, x0 + 560, y + 2)
    # 网口卡（同 AP 口径）
    card(d, (60, 900, 1000, 1120), light)
    d.text((86, 922), "有线网口", font=font(28, True), fill=T)
    d.text((86, 962), "实际连接速率 · 已连接恒绿", font=font(20), fill=S)
    for i, (n, sp, up, c) in enumerate([("LAN1", "1.0 Gbps", True, GREEN),
                                        ("LAN2", "100 Mbps", True, RED)]):
        y = 1002 + i * 42
        d.text((92, y), n, font=font(22), fill=T)
        d.text((210, y), sp, font=font(22, True), fill=(c if up else S))
        d.text((400, y), "● 已连接" if up else "○ 未连接", font=font(22),
               fill=(GREEN if up else S))
    return im

# ---------- 后台 / 系统 ----------
def sys(light):
    im = Image.new("RGB", (W, H), (LIGHT_BG if light else DARK_BG))
    d = ImageDraw.Draw(im)
    T = LIGHT_TXT if light else DARK_TXT
    S = LIGHT_SUB if light else DARK_SUB
    d.text((60, 34), "系统后台", font=font(34, True), fill=T)
    d.text((W - 430, 40), "2026-12-17 09:34:12", font=font(28), fill=T)
    d.text((W - 430, 76), "设备时间 · 本地", font=font(21), fill=S)
    tabs = ["系统", "模式", "网络", "无线", "主题更新", "高级"]
    for i, t in enumerate(tabs):
        x = 60 + i * 150
        on = (i == 0)
        d.rounded_rectangle([x, 100, x + 138, 142], radius=8,
                            fill=(GREEN if on else (LIGHT_CARD if light else DARK_CARD)),
                            outline=(LIGHT_LINE if light else DARK_LINE), width=2)
        d.text((x + 16, 110), t, font=font(22, on), fill=((255, 255, 255) if on else T))
    items = [("主机名", "RAX3000Q"), ("型号", "某厂 AX3000"), ("固件", "VS010 · 6.18"),
             ("内核", "Linux 6.18.64"), ("主题版本", "25.12-1 (apk)"),
             ("运行时长", "02:14:38"), ("本地时间", "2026-12-17 09:34:12")]
    card(d, (60, 166, 1300, 560), light)
    d.text((86, 186), "系统信息", font=font(26, True), fill=T)
    for i, (k, v) in enumerate(items):
        y = 230 + i * 44
        d.text((92, y), k, font=font(22), fill=S)
        d.text((330, y), v, font=font(22, True), fill=T)
    card(d, (1330, 166, W - 60, 560), light)
    d.text((1356, 186), "主题更新", font=font(26, True), fill=T)
    d.text((1356, 232), "检查主题更新（LuCI → 系统 → 自定义命令）", font=font(21), fill=S)
    d.text((1356, 268), "每半月 04:17 自动 · 免重启", font=font(21), fill=S)
    d.rounded_rectangle([1356, 320, 1560, 366], radius=8, fill=GREEN)
    d.text((1392, 331), "检查更新", font=font(22, True), fill=(255, 255, 255))
    card(d, (60, 580, W - 60, 900), light)
    d.text((86, 600), "有线网口", font=font(26, True), fill=T)
    d.text((86, 636), "实际连接速率 · 已连接恒绿", font=font(20), fill=S)
    for i, (n, sp, up, c) in enumerate([("LAN1", "1.0 Gbps", True, GREEN),
                                        ("LAN2", "100 Mbps", True, RED),
                                        ("LAN3", "1.0 Gbps", True, GREEN)]):
        x = 92 + i * 380
        d.text((x, 676), n, font=font(22), fill=T)
        d.text((x + 70, 676), sp, font=font(22, True), fill=(c if up else S))
        d.text((x + 210, 676), "● 已连接" if up else "○ 未连接", font=font(22),
               fill=(GREEN if up else S))
    return im

JOBS = [
    ("R243-AP-深色.png", lambda: ap(False)),
    ("R243-AP-浅色.png", lambda: ap(True)),
    ("R243-WDS主端-深色.png", lambda: wds(False, True)),
    ("R243-WDS主端-浅色.png", lambda: wds(True, True)),
    ("R243-WDS客户端-深色.png", lambda: wds(False, False)),
    ("R243-WDS客户端-浅色.png", lambda: wds(True, False)),
    ("R243-后台-深色.png", lambda: sys(False)),
    ("R243-后台-浅色.png", lambda: sys(True)),
]

if __name__ == "__main__":
    for name, fn in JOBS:
        im = fn()
        if im.size != (W, H):
            im = im.resize((W, H))
        im.save(os.path.join(OUT, name), dpi=(DPI, DPI))
        px = im.convert("L").load()
        tot = sum(px[x, y] for y in range(0, H, 8) for x in range(0, W, 8))
        n = len(range(0, H, 8)) * len(range(0, W, 8))
        white = sum(1 for y in range(0, H, 8) for x in range(0, W, 8)
                    if im.getpixel((x, y))[:3] > (240, 244, 248))
        print("%-26s size=%s 亮度=%.1f 白占比=%.1f%%" % (
            name, im.size, tot / n, white * 100.0 / n))
