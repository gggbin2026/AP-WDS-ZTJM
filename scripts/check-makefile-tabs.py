#!/usr/bin/env python3
# ============================================================
# R401 · Makefile install 块缩进静态预检（CI 编译前 / 护栏通用）
# ------------------------------------------------------------
# OpenWrt include/package-pack.mk 的
#     "\t$(call Package/$(1)/install,$$(IDIR_$(1)))"
# 展开时，Package/<包>/install 的每一行都成为 recipe 的一部分，
# 必须以 TAB 开头；顶格或空格缩进的行会让 GNU make 在
#     $(eval $(call BuildPackage,<包>))
# 所在行报 "*** missing separator.  Stop."（#59 日志 556 实证，
# 错误行号 153 是 eval 行，不是真凶行）。
# 纯静态扫描、零 make 调用、零副作用、不修改任何文件。
# 用法: python3 scripts/check-makefile-tabs.py <包源码根>
# ============================================================
import glob, os, sys

root = sys.argv[1] if len(sys.argv) > 1 else 'package'
pat = os.path.join(root, '*', 'Makefile')
bad = []
files = sorted(glob.glob(pat))
for p in files:
    indef = False
    name = ''
    for i, raw in enumerate(open(p, 'rb').read().splitlines(), 1):
        s = raw.decode('utf-8', 'replace')
        if s.startswith('define '):
            indef = True
            name = s.strip()
            continue
        if s.startswith('endef'):
            indef = False
            continue
        if not indef or not s.strip() or s.lstrip().startswith('#'):
            continue
        # postinst/prerm 是写入控制脚本的脚本文本，不进 recipe，允许顶格；
        # 只有 /install 块（装机 recipe）强制 TAB。
        if '/install' in name and not raw.startswith(b'\t'):
            bad.append((os.path.relpath(p, os.getcwd()), i, name, s.strip()[:120]))
print('R401 缩进预检：扫 %d 份 Makefile（%s）' % (len(files), pat))
if bad:
    for f, i, n, s in bad:
        print('::error::R401 install 块非 TAB 行（会致 missing separator）：%s:%d %s | %s' % (f, i, n, s))
    sys.exit(1)
print('R401 缩进预检 OK：全部 install 块非空行均以 TAB 开头')
