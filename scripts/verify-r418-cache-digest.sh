#!/bin/sh
# 第 128 项：R418 自仓缓存 digest 真值 + 官方回退超时收紧 —— 静态断言 + 本地 HTTP 实桩真跑
python3 - <<'PYEOF'
import os,sys,io,re,json,hashlib,subprocess,tempfile,threading,urllib.request
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
FAIL=[]
def chk(c,m):
    print(('OK   ' if c else 'FAIL ')+m)
    if not c: FAIL.append(m)
def rd(p): return io.open(p,encoding='utf-8',errors='replace').read()
R=os.getcwd()
YML=rd('.github/workflows/release.yml')
FET=rd('scripts/fetch-build-asset.sh')
LC=rd('scripts/local-check.sh')
LOG=rd('修改日志.md')
LED=rd('scripts/patch-ledger.json')

# ---- 1. 静态：R418 真值来源、红线、超时 ----
for k in ['R418','ZTJM_CACHE_DIGEST_BASE','Release 资产 digest','expanded_assets','sha256:([0-9a-f]{64})']:
    chk(k in FET,'拉取器含 R418 digest 真值段：%s'%k)
chk('绝不无校验使用' in FET and '只下载+校验' in FET,'缓存「绝不无校验使用 / 只下载+校验」红线不破')
chk(FET.index('④ R399')<FET.index('⑤ R418'),'digest 为第 ⑤ 优先级，排在 SHA256SUMS.txt 之后')
chk('MANIFEST.sha256 → <name>.sha256 → --sha256/ZTJM_CACHE_SHA256 → SHA256SUMS.txt → Release 资产 digest' in FET,
    '优先级注释五者齐、口径无歧义')
for k in ['R418','--max-time 240','资产页自带 sha256 digest']:
    chk(k in YML,'release.yml 含 R418 下载步口径：%s'%k)
chk('--max-time 900' not in YML and '--tries=2 --max-time=240' not in YML,
    '官方回退不再有 900s 长超时（防 60min 上限取消）')
chk('--retry 1 --retry-delay 3' in YML and 'for i in 1 2;' in YML,'curl/wget 各 2 次、短退避')
chk('R417 根修' in YML and 'R417 SDK 可达性' in YML,'R417 可达性根修零回退')
chk('sdk618) echo "$V" | grep -qE' in YML and 'CONFIG_USE_APK' in YML,'系列硬断言 / 打包器锁定零改动')
chk('verify-r418-cache-digest.sh' in LC and '== 128.' in LC,'第 128 项已挂 local-check')
chk('## R418' in LOG,'唯一日志含 R418 补记')
chk('R410' in LED,'台账编号口径消歧仍在')

# ---- 2. 本地 HTTP 实桩真跑 fetch-build-asset.sh ----
NAME='openwrt-sdk-25.12.6-x86-64_gcc-14.3.0_musl.Linux-x86_64.tar.zst'
DATA=(b'ZTJM-FAKE-SDK-'*200)  # >1024 字节，非错误页
GOOD=hashlib.sha256(DATA).hexdigest()
STATE={'data':DATA,'digest':GOOD,'manifest':None,'page':True}
class H(BaseHTTPRequestHandler):
    def log_message(self,*a): pass
    def do_GET(self):
        p=self.path.split('?')[0]
        if p=='/expanded_assets/v1.0.33':
            if not STATE['page']: self.send_response(404); self.end_headers(); return
            html=('<html><body><a href="/releases/download/v1.0.33/%s">%s</a>'
                  '<clipboard-copy id="clipboard-button-sha256:%s">sha256:%s</clipboard-copy></body></html>'
                  )%(NAME,NAME,STATE['digest'],STATE['digest'])
            b=html.encode(); self.send_response(200); self.send_header('Content-Length',str(len(b))); self.end_headers(); self.wfile.write(b); return
        if p=='/v1.0.33/MANIFEST.sha256' and STATE['manifest']:
            b=STATE['manifest'].encode(); self.send_response(200); self.send_header('Content-Length',str(len(b))); self.end_headers(); self.wfile.write(b); return
        if p=='/v1.0.33/'+NAME:
            b=STATE['data']; self.send_response(200); self.send_header('Content-Length',str(len(b))); self.end_headers(); self.wfile.write(b); return
        self.send_response(404); self.end_headers()
srv=ThreadingHTTPServer(('127.0.0.1',0),H)
threading.Thread(target=srv.serve_forever,daemon=True).start()
PORT=srv.server_address[1]
BASE='http://127.0.0.1:%d/v1.0.33'%PORT
ROOT='http://127.0.0.1:%d/expanded_assets'%PORT
T=tempfile.mkdtemp(prefix='ztjm-r418-')
OUT=os.path.join(T,'sdk.bin')
def run(extra=None):
    env=dict(os.environ,ZTJM_CACHE_BASES=BASE,ZTJM_CACHE_DIGEST_BASE=ROOT)
    if os.path.exists(OUT): os.remove(OUT)
    cmd=['sh','scripts/fetch-build-asset.sh','--name',NAME,'--out',OUT]
    if extra: cmd+=extra
    p=subprocess.run(cmd,cwd=R,env=env,capture_output=True,text=True,timeout=60)
    return p.returncode,p.stdout+p.stderr,(open(OUT,'rb').read() if os.path.exists(OUT) else None)

# 形态1：只有 SDK 资产 + 资产页 digest（用户实际现状，无任何清单）→ 命中缓存
STATE.update(data=DATA,digest=GOOD,manifest=None,page=True)
rc,out,blob=run()
chk(rc==0 and blob==DATA,'形态1 只传资产即命中自仓缓存（rc=0 / 逐字节一致）')
chk('命中自仓缓存' in out and '校验真值=Release 资产 digest' in out,'形态1 日志点名 digest 真值来源')
chk('回退官方' not in out,'形态1 不回退官方下载')

# 形态2：资产内容被改坏（digest 仍是好值）→ 判红删残件
STATE['data']=DATA+b'CORRUPT'
rc,out,blob=run()
chk(rc!=0 and blob is None,'形态2 坏资产判红且删残件')
chk('sha256 不符' in out and '拒绝使用损坏缓存' in out,'形态2 错误行指向逐字节校验')

# 形态3：MANIFEST 提供且一致 → 仍优先清单（优先级不破）
STATE.update(data=DATA,manifest='%s  %s\n'%(GOOD,NAME))
rc,out,blob=run()
chk(rc==0 and blob==DATA and '校验真值=MANIFEST.sha256' in out,'形态3 MANIFEST 优先于 digest')
STATE['manifest']=None

# 形态4：MANIFEST 真值与 --sha256 不符 → 双保险拒写（防清单被改坏）
STATE['manifest']='%s  %s\n'%(GOOD,NAME)
rc,out,blob=run(['--sha256','0'*64])
chk(rc!=0 and blob is None and '拒绝信任说谎的清单' in out,'形态4 WANT 与清单真值不符时双保险拒写')
# 形态4b：只 digest（无清单）时 --sha256 先被采用，下载内容不符仍逐字节判红
STATE['manifest']=None
rc,out,blob=run(['--sha256','0'*64])
chk(rc!=0 and blob is None and 'sha256 不符' in out,'形态4b 无清单时 --sha256 不符仍由内容校验拒写')

# 形态5：资产页不可达 + 无任何清单 → 判红（红线不破，不静默用）
STATE['page']=False
rc,out,blob=run()
chk(rc!=0 and blob is None and '全部候选均无可用缓存/校验真值' in out,'形态5 无真值必判红回退官方')
srv.shutdown()

# ---- 3. 在线真值形态（可达时才核，外网波动不判红）----
try:
    pg=urllib.request.urlopen(urllib.request.Request(
        'https://github.com/gggbin2026/AP-WDS-ZTJM/releases/expanded_assets/v1.0.33',
        headers={'User-Agent':'Mozilla/5.0'}),timeout=20).read().decode('utf-8','replace')
    j=pg.find(NAME)
    m=re.search(r'sha256:([0-9a-f]{64})',pg[j:j+4000]) if j>=0 else None
    chk(j>=0 and m is not None and m.group(1)=='1864152619092e781fa36a401960c8e9ae42d6a364c44ee5f0b197ca5f3c0fcc',
        '在线核验：v1.0.33 资产页 25.12.6 SDK digest 与用户上传件一致')
    chk('openwrt-sdk-24.10.8-x86-64_gcc-13.3.0_musl.Linux-x86_64.tar.zst' in pg,
        '在线核验：24.10.8 SDK 资产同在 v1.0.33')
except Exception as e:
    print('SKIP 在线资产页不可达（不判红）：%s'%e)

print()
if FAIL: print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R418 复核通过：digest 真值五形态实桩 + 官方回退超时 + 红线全过')
PYEOF
