#!/usr/bin/env python3
# ============================================================
# R340 · 发布侧包体真值校验（唯一真值入口，供 release.yml 与主件共用口径）
# R344 · apk 口径修正：25.12 现行是 apk-tools v3 的 ADB 容器（头 ADBd）。
# R346 · ipk 口径修正（5.4 run #36 实证）：24.10 的 scripts/ipkg-build 产出的
#        合法 opkg .ipk 是 `gzip(tar of ./debian-binary ./data.tar.gz ./control.tar.gz)`，
#        文件头正是 1f 8b 08 00 00 00 00 00 00 03（gzip -n），不是 ar 归档。
#        R340 把"gzip 头"一律归类 apk:gzip-tar-segments(v2)，于是把 24.10 真 ipk 误杀。
#        本版按【tar 内成员】区分两种 gzip：含 debian-binary/control.tar.gz/data.tar.gz
#        → 24.10 opkg ipk；否则才是 apk v2 段。ipk 仍额外校验 control 的 Architecture: all。
# ------------------------------------------------------------
# 背景（R340 修的真缺口）：R336 的"内核↔格式四层硬隔离"把【包体 magic】
# 放在拉取侧（ztjm-latest-fetch.sh / 接线主件），而主题仓发布侧只验
#  ① 扩展名 .ipk/.apk  ② buildinfo 文本里的 label/fmt/kernel_series/sdk 系列
# 从不读实际包体前 8 字节；latest-release.json 的 formats[ext].expected_magic
# 是**写死的声明字符串**，不是从字节读出的真值。
#
# 用法：
#   python3 scripts/verify-package-magic.py ipk  <包1> [包2...]
#   python3 scripts/verify-package-magic.py apk   <包1> [包2...]
#   python3 scripts/verify-package-magic.py auto <包1> [包2...]   # 按扩展名判定
# 失败：打印 ::error:: + 文件前 64 字节 hex + file 结果 + 期望/实得 magic，exit 1。
# 只读，绝不改写包、不解压安装、不联网、不启服务。
# ============================================================
import sys, os, io, tarfile, struct, gzip, subprocess

# 唯一真值分类：发布侧、清单、拉包侧、两接线主件共用同一组字符串
MAGIC = {
    'ipk': 'ar:!<arch>+debian-binary+control.tar.gz+data.tar.gz',  # 基准口径（ar 形态）
    'apk': 'apk:adb-v3(ADBd)',                                      # 25.12 现行主口径
}
IPK_GZIP_TAR = 'ipk:gzip-tar(24.10 opkg)'   # 24.10 SDK 现行真 ipk（gzip 包 tar）
APK_V2 = 'apk:gzip-tar-segments(v2)'
ALLOWED = {
    'ipk': {MAGIC['ipk'], IPK_GZIP_TAR},
    'apk': {MAGIC['apk'], APK_V2},
}
IPK_TAR_MEMBERS = {'debian-binary', 'control.tar.gz', 'data.tar.gz'}

def tar_names(raw):
    t = tarfile.open(fileobj=io.BytesIO(raw))
    return {m.name.lstrip('./').lstrip('/') for m in t.getmembers()}, t

def gzip_to_tar_names(d):
    """首个 gzip 成员解压后能否得到 24.10 opkg ipk 的三件套"""
    try:
        raw = gzip.GzipFile(fileobj=io.BytesIO(d)).read()
        names, t = tar_names(raw)
        return (names, t) if IPK_TAR_MEMBERS <= names else (None, None)
    except Exception:
        return None, None

def classify(d):
    """从实际字节读出格式真值（与 release.yml 的 act / 清单 magic_actual 同口径）"""
    if d[:8] == b'!<arch>\n':
        return MAGIC['ipk'] if (b'debian-binary' in d[:4096] and b'control.tar.gz' in d[:4096]
                                and b'data.tar.gz' in d[:65536]) else 'ar:!<arch>(控制段不全)'
    if d[:4] == b'ADBd':
        # adb 块序列：首块必须是 ADB 块（32 位小端 tag/size，低 2 位为类型 0x0=ADB）
        if len(d) >= 8:
            tag = struct.unpack('<I', d[4:8])[0]
            if tag & 0x3 == 0 and (tag >> 2) > 0:
                return MAGIC['apk']
        return 'apk:ADBd(块头不全)'
    if d.startswith(b'\x1f\x8b\x08'):
        names, _ = gzip_to_tar_names(d)
        return IPK_GZIP_TAR if names else APK_V2
    return 'unknown:' + d[:8].hex()

def control_bytes(d, got):
    """从两种 ipk 容器里取出 control.tar.gz 的真实字节"""
    if got == MAGIC['ipk']:
        off = 8
        while off + 60 <= len(d):
            h = d[off:off+60]
            name = h[0:16].decode(errors='replace').strip()
            try: size = int(h[48:58].decode(errors='replace').strip() or 0)
            except ValueError: break
            b = d[off+60:off+60+size]
            if name.rstrip('/') == 'control.tar.gz': return b
            off += 60 + size + (size % 2)
        return b''
    if got == IPK_GZIP_TAR:
        names, t = gzip_to_tar_names(d)
        if not t: return b''
        for m in t.getmembers():
            if m.name.lstrip('./').lstrip('/') == 'control.tar.gz':
                return t.extractfile(m).read()
    return b''

def describe(p, fmt):
    d = open(p, 'rb').read()
    head = d[:64]
    hexs = head.hex(' ')
    try:
        ft = subprocess.run(['file', '-b', p], capture_output=True, text=True, timeout=10).stdout.strip()
    except Exception:
        ft = '(file 不可用)'
    got = classify(d)
    want = MAGIC[fmt]
    ok = got in ALLOWED[fmt]
    detail = ''
    if fmt == 'ipk' and ok:
        # 控制段 Architecture 真值（24.10 opkg 自洽项，与主件 R336 同口径）
        ctl = control_bytes(d, got)
        if ctl:
            try:
                t = tarfile.open(fileobj=io.BytesIO(ctl), mode='r:gz')
                nm = './control' if './control' in t.getnames() else 'control'
                c = t.extractfile(nm).read().decode(errors='replace')
                if 'Architecture: all' not in c:
                    ok = False; detail = ' (control 缺 Architecture: all)'
                else: detail = ' (Architecture: all)'
            except Exception as e:
                ok = False; detail = ' (control.tar.gz 解析失败: %s)' % str(e)[:80]
        else:
            ok = False; detail = ' (ipk 缺 control.tar.gz)'
    elif fmt == 'apk' and got == MAGIC['apk']:
        detail = ' (apk-tools v3 ADB 容器 / 25.12 现行)'
    return ok, want, got, hexs, ft, detail

def main():
    if len(sys.argv) < 3:
        print('用法: verify-package-magic.py <ipk|apk|auto> <包...>', file=sys.stderr); return 2
    mode = sys.argv[1]; files = sys.argv[2:]
    bad = 0
    for p in files:
        fmt = mode if mode in ('ipk', 'apk') else (p.rsplit('.', 1)[-1].lower())
        if fmt not in ('ipk', 'apk'):
            print('::error::无法判定格式: %s (mode=%s)' % (p, mode)); bad += 1; continue
        if not os.path.isfile(p):
            print('::error::包不存在: %s' % p); bad += 1; continue
        ok, want, got, hexs, ft, detail = describe(p, fmt)
        if ok:
            print('[pkg-magic] ✅ %s → .%s / %s%s (%d B / %s)' % (os.path.basename(p), fmt, got, detail, os.path.getsize(p), ft))
        else:
            bad += 1
            print('::error::包体格式与内核不符: %s 期望 .%s / %s（允许 %s），实得 %s%s' % (
                os.path.basename(p), fmt, want, ' | '.join(sorted(ALLOWED[fmt])), got, detail))
            print('::error::  前 64 字节 hex: %s' % hexs)
            print('::error::  file: %s / 大小 %d B' % (ft, os.path.getsize(p)))
            print('::error::  这是发布侧硬断言：拒绝把错格式包发上 Release（固件仓解包步不会再背锅）')
    return 1 if bad else 0

if __name__ == '__main__':
    sys.exit(main())
