#!/usr/bin/env python3
# ============================================================
# R340 · 发布侧包体真值校验（唯一真值入口，供 release.yml 与主件共用口径）
# ------------------------------------------------------------
# 背景（R340 修的真缺口）：R336 的"内核↔格式四层硬隔离"把【包体 magic】
# 放在拉取侧（ztjm-latest-fetch.sh / 接线主件），而主题仓发布侧只验
#  ① 扩展名 .ipk/.apk  ② buildinfo 文本里的 label/fmt/kernel_series/sdk 系列
# 从不读实际包体前 8 字节；latest-release.json 的 formats[ext].expected_magic
# 是**写死的声明字符串**，不是从字节读出的真值。
# 结果：一个"名字叫 .ipk、内容却是 apk(gzip-tar)"的包能一路绿灯发到 Release，
# 清单还替它背书"expected_magic=ar:!<arch>..."，固件仓按清单信任下载、
# 到解包步才报「不是 opkg ipk(ar) 包」——即 5.4 run #12 的现场。
#
# 用法：
#   python3 scripts/verify-package-magic.py ipk  <包1> [包2...]
#   python3 scripts/verify-package-magic.py apk   <包1> [包2...]
#   python3 scripts/verify-package-magic.py auto <包1> [包2...]   # 按扩展名判定
# 失败：打印 ::error:: + 文件前 64 字节 hex + file 结果 + 期望/实得 magic，exit 1。
# 只读，绝不改写包、不解压安装、不联网、不启服务。
# ============================================================
import sys, os, io, tarfile, subprocess

def describe(p, fmt):
    d = open(p, 'rb').read()
    head = d[:64]
    hexs = head.hex(' ')
    try:
        ft = subprocess.run(['file', '-b', p], capture_output=True, text=True, timeout=10).stdout.strip()
    except Exception:
        ft = '(file 不可用)'
    if fmt == 'ipk':
        want = 'ar:!<arch>+debian-binary+control.tar.gz+data.tar.gz'
        ok = (d[:8] == b'!<arch>\n' and b'debian-binary' in d[:4096]
              and b'control.tar.gz' in d[:4096] and b'data.tar.gz' in d[:65536])
        got = 'ar:!<arch>' if d[:8] == b'!<arch>\n' else ('gzip/apk' if d.startswith(b'\x1f\x8b\x08') else 'unknown:' + hexs[:8])
        detail = ''
        if ok:
            # 控制段 Architecture 真值（24.10 opkg 自洽项，与主件 R336 同口径）
            off = 8; ctl = b''
            while off + 60 <= len(d):
                h = d[off:off+60]
                name = h[0:16].decode(errors='replace').strip()
                try: size = int(h[48:58].decode(errors='replace').strip() or 0)
                except ValueError: break
                b = d[off+60:off+60+size]
                if name.rstrip('/') == 'control.tar.gz': ctl = b; break
                off += 60 + size + (size % 2)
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
        return ok, want, got, hexs, ft, detail
    else:
        want = 'apk:gzip-tar-segments'
        ok = d.startswith(b'\x1f\x8b\x08') and not d.startswith(b'!<arch>\n')
        got = 'gzip/apk' if d.startswith(b'\x1f\x8b\x08') else ('ar:!<arch>' if d[:8] == b'!<arch>\n' else 'unknown:' + hexs[:8])
        return ok, want, got, hexs, ft, ''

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
            print('::error::包体格式与内核不符: %s 期望 .%s / %s，实得 %s%s' % (os.path.basename(p), fmt, want, got, detail))
            print('::error::  前 64 字节 hex: %s' % hexs)
            print('::error::  file: %s / 大小 %d B' % (ft, os.path.getsize(p)))
            print('::error::  这是发布侧硬断言：拒绝把错格式包发上 Release（固件仓解包步不会再背锅）')
    return 1 if bad else 0

if __name__ == '__main__':
    sys.exit(main())
