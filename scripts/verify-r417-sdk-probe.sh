#!/bin/sh
# 第 127 项：R417 SDK 探测可达性根修 —— 抽 release.yml 真段 + 假 curl 桩真跑两形态
python3 - <<'PYEOF'
import os,sys,io,re,subprocess,shutil,tempfile
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8').read()
R=os.getcwd(); YML=rd('.github/workflows/release.yml')
LC=rd('scripts/local-check.sh'); LG=rd('修改日志.md')
TOT=rd('docs/三包分模式架构-现行口径.md'); LED=rd('scripts/patch-ledger.json')

# ---- 1. 静态：根修在位、不变量不破 ----
for k in ['R417 根修','HTTP $code / ${len}B','候选不可达，跳过','%{http_code}','10485760','R417 SDK 可达性']:
    chk(k in YML,'release.yml 含可达性根修：%s'%k)
chk(YML.count('probe()')==1 and 'for f in $(curl -sSL' in YML,'probe 仍唯一且改为逐候选校验')
chk('FALLBACK618_LIST=(' in YML and '25.12.6/targets/x86/64' in YML,'25.12.6 x86/64 兜底链保留')
chk('sdk618) echo "$V" | grep -qE' in YML and '/releases/25\\.12\\.' in YML,'sdk618 的 25.12 系列硬断言不破')
chk('sdk54)  echo "$V" | grep -qE' in YML and '/releases/24\\.10\\.' in YML,'sdk54 的 24.10 系列硬断言不破')
chk('- label: 5.4-ipk' in YML and '- label: 6.18-apk' in YML and 'fmt: apk' in YML and 'fmt: ipk' in YML,
    'matrix 两行 / 格式口径零改动')
chk('CONFIG_USE_APK' in YML and 'WANT_USE_APK="y"' in YML,'R342 打包器锁定零改动')
chk('ZTJM_CACHE_TAGS' in YML and 'fetch-build-asset.sh' in YML and '绝不无校验' in rd('scripts/fetch-build-asset.sh'),'缓存校验红线不破')

# ---- 2. 抽真段 + 假 curl 桩真跑 ----
lines=YML.splitlines()
a=next(i for i,l in enumerate(lines) if '- id: sdk' in l)
b=next(i for i,l in enumerate(lines) if l.startswith('  # ---------------- 编译'))
seg=[]
for l in lines[a:b]:
    if l.startswith('          '): seg.append(l[10:])
    elif l.strip()=='' : seg.append('')
seg='\n'.join(seg)
# 去 YAML 键，只留 run 体
i=seg.find('set -e'); assert i>=0; seg=seg[i:]
# GitHub 表达式里含 format('{0}')，简单 [^}]* 正则会截断；按行整体替换
seg='\n'.join(
    ('TARGET_54=( 24.10.8 24.10.7 24.10.6 )' if 'TARGET_54=(' in l and '${{' in l else
     'TARGET_618=( 25.12.6 25.12.5 25.12.4 )' if 'TARGET_618=(' in l and '${{' in l else
     re.sub(r'\$\{\{[^}]*\}\}','',l)) for l in seg.splitlines())
seg=seg.replace('>> "$GITHUB_OUTPUT"','>> "$ZTJM_FAKE_OUT"')
chk('probe()' in seg and 'emit_out sdk618' in seg,'抽到 prepare 真段（probe/pick/fallback/emit_out 全在）')

# 假 curl：目录页给 SDK 名；HEAD 按 ZTJM_FAKE_QUAL 控制 qualcommax 可达性
STUB=r'''#!/bin/sh
# 参数形如：-sSIL --max-time N -o /dev/null -w %{http_code} URL 或 -sSL URL/ 或 -sSIL URL
URL=""; MODE="body"; OUT="/dev/null"
while [ $# -gt 0 ]; do
  case "$1" in
    -sSIL) MODE="head" ;;
    -sSL) MODE="dir" ;;
    -o) shift; OUT="$1" ;;
    -w) shift; WANTCODE=1 ;;
    --max-time) shift ;;
    http*) URL="$1" ;;
  esac
  shift
done
NAME=""
case "$URL" in
  */targets/qualcommax/ipq50xx/)
      case "$URL" in *24.10.*) NAME="" ;; *) NAME="openwrt-sdk-25.12.6-qualcommax-ipq50xx_gcc-14.3.0_musl.Linux-x86_64.tar.zst" ;; esac ;;
  */targets/x86/64/) case "$URL" in
       *25.12.6*) NAME="openwrt-sdk-25.12.6-x86-64_gcc-14.3.0_musl.Linux-x86_64.tar.zst" ;;
       *24.10.8*) NAME="openwrt-sdk-24.10.8-x86-64_gcc-13.3.0_musl.Linux-x86_64.tar.zst" ;;
     esac ;;
esac
if [ "$MODE" = "dir" ]; then
  if [ -n "$NAME" ]; then printf '<a href="%s">%s</a>\n' "$NAME" "$NAME"; fi
  exit 0
fi
# HEAD：qualcommax 的 SDK 文件按桩开关返回 403 或 200；x86/64 恒可达
CODE=200; LEN=88000000
case "$URL" in
  *qualcommax/ipq50xx/*) if [ "${ZTJM_FAKE_QUAL:-0}" != "1" ]; then CODE=403; LEN=0; fi ;;
esac
if [ "$MODE" = "head" ] && [ "${WANTCODE:-0}" = "1" ]; then printf '%s' "$CODE"; exit 0; fi
if [ "$MODE" = "head" ]; then printf 'HTTP/2 %s\r\ncontent-length: %s\r\ncontent-type: application/octet-stream\r\n' "$CODE" "$LEN"; exit 0; fi
exit 0
'''
tmp=tempfile.mkdtemp(prefix='ztjm-r417-')
try:
    stub=tmp+'/curl'; io.open(stub,'w').write(STUB); os.chmod(stub,0o755)
    for qual,label,expect618 in [(0,'qualcommax 目录有名字但 HEAD 403（#60 形态）','25.12.6/targets/x86/64'),
                                 (1,'qualcommax 真可达（不误杀）','25.12.6/targets/qualcommax/ipq50xx')]:
        out=tmp+'/out-%s'%qual; io.open(out,'w').write('')
        script=tmp+'/run-%s.sh'%qual
        io.open(script,'w').write('export PATH="%s:$PATH"\nexport ZTJM_FAKE_QUAL=%s\nexport ZTJM_FAKE_OUT=%s\nexport GITHUB_OUTPUT=%s\nset -e\n%s\n'%(tmp,qual,out,out,seg))
        p=subprocess.run(['bash',script],capture_output=True,text=True,timeout=120)
        o=io.open(out,encoding='utf-8').read()
        s54=next((l.split('=',1)[1] for l in o.splitlines() if l.startswith('sdk54=')),'')
        s618=next((l.split('=',1)[1] for l in o.splitlines() if l.startswith('sdk618=')),'')
        print('  [实桩 %s] rc=%s / sdk54=%s / sdk618=%s'%(label,p.returncode,s54 or '空',s618 or '空'))
        if p.returncode!=0: print('   stdout:',p.stdout[-800:]); print('   stderr:',p.stderr[-400:])
        chk(p.returncode==0 and s54 and s618,'%s → prepare 正常产出两个 SDK URL'%label)
        chk('/releases/24.10.' in s54 and '/releases/25.12.' in s618,'%s → 系列硬断言守住'%label)
        chk(expect618 in s618,'%s → sdk618 选中 %s'%(label,expect618))
        chk('候选不可达，跳过' in (p.stdout+p.stderr) or qual==1,
            '%s → 不可达候选有 warning 记录'%label)
        chk('R417 SDK 可达性' in (p.stdout+p.stderr),'%s → 诊断段真跑'%label)
    # 形态 3：所有 25.12 目录都无名字 → 仍走 x86/64 兜底链、不空输出
    chk('fallback_pick "${FALLBACK618_LIST[@]}"' in seg,'兜底链在抽出的真段中（不会被跳过）')
finally:
    shutil.rmtree(tmp,ignore_errors=True)

# ---- 3. 全仓消歧 ----
for nm,s in [('唯一日志',LG),('现行总纲',TOT),('台账',LED),('发布链',YML)]:
    chk('R417' in s,'%s 同步 R417 口径'%nm)
chk('verify-r417-sdk-probe.sh' in LC and '== 127.' in LC,'第 127 项已挂 local-check')
print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R417 SDK 探测可达性复核通过：真段实桩两形态 / 系列断言 / 不变量 / 全仓消歧')
PYEOF
