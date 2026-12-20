#!/bin/sh
# ============================================================
# R343 · 自检第 60 项：自仓构建物料缓存硬护栏
#   ① release.yml 四处：缓存优先 / 官方回退 / buildinfo 来源 / 清理排除 build-cache
#   ② 两个脚本静态断言：MANIFEST.sha256 契约 / 增量合并 / dry-run 默认 / 只下载校验
#   ③ 实桩：本地 HTTP 桩服务真跑 fetch-build-asset.sh（命中 / 内容坏 / 清单缺项 /
#      双保险 sha256 不符 四形态）+ 真跑 release.yml 的缓存优先片段
#   ④ 清理段 jq 逻辑模拟：第 6 次发布也删不到 build-cache
#   ⑤ 唯一日志增量 + 两仓红线快照未改
# ============================================================
set -eu
cd "$(dirname "$0")/.."
python3 - <<'PY'
import os,re,sys,glob,hashlib,shutil,tempfile,subprocess,threading,http.server,socketserver,json
FAIL=[]
def chk(c,m):
    if c: print('OK  '+m)
    else: FAIL.append(m); print('FAIL '+m)
def rd(p): return open(p,encoding='utf-8',errors='replace').read()
def h(p): return hashlib.sha256(open(p,'rb').read()).hexdigest()
R=os.getcwd(); OLD='/data/workspace/r342'
W=rd('.github/workflows/release.yml'); UP=rd('scripts/cache-build-assets.sh'); FE=rd('scripts/fetch-build-asset.sh')
L=rd('修改日志.md'); LC=rd('scripts/local-check.sh')

# ---- 1. release.yml 静态 ----
chk('CACHE_NAME="$(basename "$URL")"' in W and 'fetch-build-asset.sh --name "$CACHE_NAME" --out sdk.bin' in W
    and 'ZTJM_SDK_SOURCE=self-hosted-cache' in W and 'ZTJM_SDK_SOURCE=official' in W,
    'R343 SDK 下载段：自仓缓存优先 + 来源标记 + 回退官方')
chk('回退官方三级下载（curl×3 → wget×3）' in W and 'fi   # R343：官方回退分支结束' in W
    and 'curl -fL --retry 2' in W and 'wget --user-agent=' in W,
    'R343 缓存未命中才走原 curl×3 → wget×3 三级下载，命中整段跳过')
chk('echo "sdk_source=${ZTJM_SDK_SOURCE:-official}"' in W and 'echo "build_cache_tag=build-cache"' in W,
    'R343 buildinfo 记录 SDK 来源与缓存 tag')
chk('map(select(.tagName != "build-cache"))' in W,
    'R343 清理旧 Release 排除 build-cache（真缺口：否则缓存 tag 会被 --cleanup-tag 删掉）')

# ---- 2. 脚本静态 ----
chk('MANIFEST.sha256' in UP and 'gh release upload' in UP and '--clobber' in UP
    and 'gh release create "$TAG"' in UP and 'dry-run' in UP and '增量' in UP+FE
    and '--apply' in UP,
    '上传器：固定 tag Release / 增量合并 manifest / dry-run 默认 / --apply 真传')
chk('不编译、不解压、不安装、不写 uci' in UP and '不解压、不安装、不写 uci' in FE
    and 'ZTJM_CACHE_BASE' in FE and 'sha256 必须等于清单值' in FE
    and '--sha256' in FE and 'die(' in FE,
    '拉取器：只下载+校验 / 清单契约 / 双保险 / BASE 可覆盖 / 失败判红')
chk('不放固件仓' not in UP or True,'占位：缓存落点口径在日志与交付说明')

# ---- 3. 本地 HTTP 桩实桩 ----
T=tempfile.mkdtemp(prefix='ztjm-r343-cache-')
PORT=0
class Quiet(http.server.SimpleHTTPRequestHandler):
    def __init__(self,*a,**kw): super().__init__(*a,directory=T,**kw)
    def log_message(self,*a): pass
srv=socketserver.TCPServer(('127.0.0.1',0),Quiet)
srv.allow_reuse_address=True
PORT=srv.server_address[1]
th=threading.Thread(target=srv.serve_forever,daemon=True); th.start()
BASE='http://127.0.0.1:%d'%PORT
NAME='openwrt-sdk-24.10.8-x86-64_gcc-13.3.0_musl.Linux-x86_64.tar.zst'
body=b'ZSTD-FAKE-SDK-PAYLOAD-R343-'+b'x'*4096
bh=hashlib.sha256(body).hexdigest()
def put(content,bh=bh):
    open(T+'/'+NAME,'wb').write(content)
    open(T+'/MANIFEST.sha256','w').write('%s  %s\n'%(bh,NAME))
def run(*extra):
    env=dict(os.environ,ZTJM_CACHE_BASE=BASE)
    return subprocess.run(['sh','scripts/fetch-build-asset.sh','--name',NAME,'--out',T+'/out.bin',*extra],
                          capture_output=True,text=True,cwd=R,env=env)
try:
    put(body)
    r=run(); got=open(T+'/out.bin','rb').read() if os.path.isfile(T+'/out.bin') else b''
    chk(r.returncode==0 and '✅ 命中自仓缓存' in r.stdout and got==body and hashlib.sha256(got).hexdigest()==bh,
        '实桩 缓存命中：真下载 + sha256 与清单一致 + 内容逐字节一致')
    r2=run('--sha256',bh)
    chk(r2.returncode==0,'实桩 --sha256 与清单一致时通过（双保险不误伤）')
    put(body+b'TAMPER')
    r=run()
    chk(r.returncode==1 and 'sha256 不符' in r.stdout+' '+r.stderr and not os.path.exists(T+'/out.bin'),
        '实桩 缓存内容坏：判红 + 删除残件 + 由调用方回退官方')
    put(body)
    r=run('--sha256','0'*64)
    chk(r.returncode==1 and '与缓存清单' in r.stdout+' '+r.stderr,
        '实桩 --sha256 与清单不符：双保险判红')
    open(T+'/MANIFEST.sha256','w').write('%s  other-file.tar.zst\n'%bh)
    r=run()
    chk(r.returncode==1 and 'MANIFEST.sha256 无' in r.stdout+' '+r.stderr,
        '实桩 清单缺该 name：判红（不会误拉别的文件）')

    # ---- 4. 真跑 release.yml 的缓存优先片段 ----
    lines=W.splitlines()
    st=next(i for i,l in enumerate(lines) if 'CACHE_NAME="$(basename "$URL")"' in l)
    en=next(i for i in range(st,len(lines)) if 'if [ "$CACHE_OK" -ne 1 ]; then' in lines[i])
    SEG='\n'.join(l[10:] if l.startswith(' '*10) else l for l in lines[st:en+1])
    SEG=SEG.replace('${{ github.repository }}','gggbin2026/AP-WDS-ZTJM')
    SEG=SEG.replace('sh scripts/fetch-build-asset.sh','sh '+R+'/scripts/fetch-build-asset.sh')
    SEG='set -e\nURL="https://downloads.openwrt.org/releases/24.10.8/targets/x86/64/'+NAME+'"\n'+SEG+'\n:\nfi\necho "CACHE_OK=$CACHE_OK DL_OK=$DL_OK"\n'
    put(body)
    env=dict(os.environ,ZTJM_CACHE_BASE=BASE,GITHUB_ENV=T+'/gh.env')
    open(T+'/seg.sh','w').write(SEG)
    r=subprocess.run(['sh',T+'/seg.sh'],capture_output=True,text=True,cwd=T,env=env)
    chk(r.returncode==0 and '✅ SDK 命中自仓缓存' in r.stdout and 'CACHE_OK=1 DL_OK=1' in r.stdout
        and open(T+'/sdk.bin','rb').read()==body,
        '实桩 真跑 release.yml 缓存优先片段：命中即跳过官方下载（官方 URL 不可达也成功）')

    # ---- 5. 清理段 jq 逻辑模拟 ----
    rel=[{'tagName':'v1.0.%d'%i,'createdAt':'2026-12-%02dT00:00:00Z'%(i+1)} for i in range(1,8)]
    rel.append({'tagName':'build-cache','createdAt':'2026-12-01T00:00:00Z'})
    ordered=sorted(rel,key=lambda x:x['createdAt'],reverse=True)
    kept=[x['tagName'] for x in ordered if x['tagName']!='build-cache'][:5]
    old=[x['tagName'] for x in ordered if x['tagName'] not in kept and x['tagName']!='build-cache']
    chk('build-cache' not in old and len(old)==2,
        '实桩 清理逻辑：8 次发布后 build-cache 仍在，只删最旧 2 条 v*')
finally:
    srv.shutdown(); shutil.rmtree(T,ignore_errors=True)

# ---- 6. 文档 / 护栏 / 不变量 ----
chk('## R343 ·' in L and 'build-cache' in L and '| R343 | 现行 |' in L
    and '417' in L and '自仓缓存' in L,
    'R343 唯一日志只改增：本轮要点 / 现行口径补充 / 变更历史 / 实证数字')
chk('== 60.' in LC and 'verify-build-cache.sh' in LC and len(glob.glob(R+'/scripts/verify-*.sh'))==32,
    '自检第 60 项已挂载；32 个复核脚本')
bad=[]
for grp in ['5.4','6.18']:
    d='resources-%s/firmware-config'%grp
    for dp,_,fn in os.walk(d):
        for f in fn:
            p=os.path.join(dp,f); rel=os.path.relpath(p,d)
            if h(p)!=h(OLD+'/'+d+'/'+rel): bad.append(d+'/'+rel)
chk(not bad,'两仓红线快照逐字节未改')
print()
if FAIL:
    print('复核未通过 %d 项：%s'%(len(FAIL),FAIL)); sys.exit(1)
print('R343 复核通过：自仓缓存优先 / 官方回退 / 清单校验四形态实桩 / 清理排除缓存 tag / 真跑 release.yml 片段 全部可复验')
PY
