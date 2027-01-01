#!/bin/sh
# 第 129 项：R419 自仓缓存优先选定 SDK（#68 根修）——抽 prepare 真段 + 增强假 curl 桩三形态
python3 - <<'PYEOF'
import os,sys,io,re,subprocess,shutil,tempfile,urllib.request
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd(); YML=rd('.github/workflows/release.yml'); LC=rd('scripts/local-check.sh')
LOG=rd('修改日志.md'); RM=rd('README.md'); TOT=rd('docs/三包分模式架构-现行口径.md')
LED=rd('scripts/patch-ledger.json'); GEN=rd('scripts/gen-release-notes.sh')

# ---- 1. 静态：根修在位、不变量不破 ----
for k in ['R419','自仓缓存优先选定 SDK','cache_sdk()','CACHE_NAMES','R419 缓存资产',
          'R419 SDK 来源：自仓缓存命中','R419 SDK 来源：缓存页不可达']:
    chk(k in YML,'prepare 含 R419 缓存优先段：%s'%k)
chk('回退官方下载（curl×2 → wget×2 / 240s 上限）' in YML,'下载步回退文案消歧（不再写三级 curl×3）')
chk('R417 根修' in YML and 'R417 SDK 可达性' in YML and 'CONFIG_USE_APK' in YML,
    'R417 探测 / R342 打包器锁定零回退')
chk('sdk618) echo "$V" | grep -qE' in YML and 'sdk54)  echo "$V" | grep -qE' in YML,'系列硬断言零改动')
chk('- label: 5.4-ipk' in YML and '- label: 6.18-apk' in YML,'matrix 两行零改动')
HIST=rd('docs/更新日志-完整历史.md')
for nm,s in [('唯一日志',LOG),('现行总纲',TOT),('台账',LED),('完整历轮',HIST)]:
    chk('R419' in s,'%s 同步 R419 口径'%nm)
chk('verify-r419-cache-first-sdk.sh' in LC and '== 129.' in LC,'第 129 项已挂 local-check')

# ---- 2. 抽 prepare 真段 + 增强假 curl 桩三形态 ----
lines=YML.splitlines()
a=next(i for i,l in enumerate(lines) if '- id: sdk' in l)
b=next(i for i,l in enumerate(lines) if l.startswith('  # ---------------- 编译'))
seg=[]
for l in lines[a:b]:
    if l.startswith('          '): seg.append(l[10:])
    elif l.strip()=='': seg.append('')
seg='\n'.join(seg)
i=seg.find('set -e'); assert i>=0; seg=seg[i:]
seg='\n'.join(
    ('TARGET_54=( 24.10.8 24.10.7 24.10.6 )' if 'TARGET_54=(' in l and '${{' in l else
     'TARGET_618=( 25.12.6 25.12.5 25.12.4 )' if 'TARGET_618=(' in l and '${{' in l else
     re.sub(r'\$\{\{[^}]*\}\}','',l)) for l in seg.splitlines())
seg=seg.replace('>> "$GITHUB_OUTPUT"','>> "$ZTJM_FAKE_OUT"')
chk('cache_sdk()' in seg and 'emit_out sdk618' in seg,'抽到 prepare 真段（R419 缓存优先 + R417 兜底全在）')

N54='openwrt-sdk-24.10.8-x86-64_gcc-13.3.0_musl.Linux-x86_64.tar.zst'
N618='openwrt-sdk-25.12.6-x86-64_gcc-14.3.0_musl.Linux-x86_64.tar.zst'
D618='1864152619092e781fa36a401960c8e9ae42d6a364c44ee5f0b197ca5f3c0fcc'
STUB=r'''#!/bin/sh
# 假 curl：expanded_assets 缓存页 / 目录页 / HEAD 三态
URL=""; MODE="body"; OUT="/dev/null"; WANTCODE=0
while [ $# -gt 0 ]; do
  case "$1" in
    -sSIL) MODE="head" ;;
    -sSL) MODE="dir" ;;
    -o) shift; OUT="$1" ;;
    -w) WANTCODE=1 ;;
    --max-time) shift ;;
    http*) URL="$1" ;;
  esac
  shift
done
case "$URL" in
  */releases/expanded_assets/v1.0.33)
    if [ "${ZTJM_FAKE_CACHE:-0}" = "1" ]; then
      printf '<a href="/releases/download/v1.0.33/__N54__">__N54__</a><clipboard-copy id="clipboard-button-sha256:__D618__">sha256:__D618__</clipboard-copy>\n'
      printf '<a href="/releases/download/v1.0.33/__N618__">__N618__</a><clipboard-copy id="clipboard-button-sha256:__D618__">sha256:__D618__</clipboard-copy>\n'
    fi
    exit 0 ;;
esac
NAME=""
case "$URL" in
  */targets/qualcommax/ipq50xx/)
      case "$URL" in *24.10.*) NAME="" ;; *) NAME="openwrt-sdk-25.12.6-qualcommax-ipq50xx_gcc-14.3.0_musl.Linux-x86_64.tar.zst" ;; esac ;;
  */targets/x86/64/) case "$URL" in
       *25.12.6*) NAME="__N618__" ;;
       *24.10.8*) NAME="__N54__" ;;
     esac ;;
esac
if [ "$MODE" = "dir" ]; then
  if [ -n "$NAME" ]; then printf '<a href="%s">%s</a>\n' "$NAME" "$NAME"; fi
  exit 0
fi
CODE=200; LEN=88000000
case "$URL" in
  *qualcommax/ipq50xx/*) if [ "${ZTJM_FAKE_QUAL:-0}" != "1" ]; then CODE=403; LEN=0; fi ;;
esac
if [ "$MODE" = "head" ] && [ "$WANTCODE" = "1" ]; then printf '%s' "$CODE"; exit 0; fi
if [ "$MODE" = "head" ]; then printf 'HTTP/2 %s\r\ncontent-length: %s\r\ncontent-type: application/octet-stream\r\n' "$CODE" "$LEN"; exit 0; fi
exit 0
'''.replace('__N54__',N54).replace('__N618__',N618).replace('__D618__',D618)

tmp=tempfile.mkdtemp(prefix='ztjm-r419-')
try:
    stub=tmp+'/curl'; io.open(stub,'w').write(STUB); os.chmod(stub,0o755)
    cases=[
      (1,1,'缓存页可达 + qualcommax HEAD 200（#68 形态）','25.12.6/targets/x86/64/'+N618,'R419 SDK 来源：自仓缓存命中'),
      (0,0,'缓存页不可达 + qualcommax HEAD 403（#60 形态）','25.12.6/targets/x86/64/'+N618,'R419 SDK 来源：缓存页不可达'),
      (0,1,'无缓存但目标架构真可达（R417 不误杀）','25.12.6/targets/qualcommax/ipq50xx/','R419 SDK 来源：缓存页不可达'),
    ]
    for cache,qual,label,expect,hint in cases:
        out=tmp+'/out-%s-%s'%(cache,qual); io.open(out,'w').write('')
        script=tmp+'/run-%s-%s.sh'%(cache,qual)
        io.open(script,'w').write('export PATH="%s:$PATH"\nexport ZTJM_FAKE_CACHE=%s\nexport ZTJM_FAKE_QUAL=%s\nexport ZTJM_FAKE_OUT=%s\nexport GITHUB_OUTPUT=%s\nset -e\n%s\n'%(tmp,cache,qual,out,out,seg))
        p=subprocess.run(['bash',script],capture_output=True,text=True,timeout=120)
        o=io.open(out,encoding='utf-8').read(); both=p.stdout+p.stderr
        s54=next((l.split('=',1)[1] for l in o.splitlines() if l.startswith('sdk54=')),'')
        s618=next((l.split('=',1)[1] for l in o.splitlines() if l.startswith('sdk618=')),'')
        print('  [实桩 %s] rc=%s / sdk54=%s / sdk618=%s'%(label,p.returncode,s54 or '空',s618 or '空'))
        if p.returncode!=0: print('   stdout:',p.stdout[-600:]); print('   stderr:',p.stderr[-400:])
        chk(p.returncode==0 and s54 and s618,'%s → prepare 正常产出两个 SDK URL'%label)
        chk('/releases/24.10.' in s54 and '/releases/25.12.' in s618,'%s → 系列硬断言守住'%label)
        chk(expect in s618,'%s → sdk618 选中 %s'%(label,expect))
        chk(hint in both,'%s → 来源诊断行可见'%label)
        chk('24.10.8/targets/x86/64/'+N54 in s54,'%s → sdk54 与缓存资产名一致'%label)
        if cache==1:
            chk(os.path.basename(s618)==N618,'#68 形态：下载步 basename == v1.0.33 缓存资产名')
            chk('R419 缓存资产' in both and N618 in both,'#68 形态：缓存资产清单进日志')
finally:
    shutil.rmtree(tmp,ignore_errors=True)

# ---- 3. 在线真值形态（可达时才核，外网波动不判红）----
try:
    pg=urllib.request.urlopen(urllib.request.Request(
        'https://github.com/gggbin2026/AP-WDS-ZTJM/releases/expanded_assets/v1.0.33',
        headers={'User-Agent':'Mozilla/5.0'}),timeout=20).read().decode('utf-8','replace')
    chk(N618 in pg and N54 in pg,'在线核验：v1.0.33 两份 x86/64 SDK 资产在位')
    j=pg.find(N618); m=re.search(r'sha256:([0-9a-f]{64})',pg[j:j+4000]) if j>=0 else None
    chk(m is not None and m.group(1)==D618,'在线核验：25.12.6 SDK digest 与 R418 拉取器真值一致')
except Exception as e:
    print('SKIP 在线资产页不可达（不判红）：%s'%e)

print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R419 复核通过：缓存优先三形态实桩 / #68 根因闭环 / 不变量与全仓消歧')
PYEOF
