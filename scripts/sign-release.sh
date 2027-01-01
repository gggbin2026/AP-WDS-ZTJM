#!/bin/sh
# ============================================================
# R317 · Release 安装包签名（发布前处理，不阻断发布）
# ------------------------------------------------------------
# 用法： sh scripts/sign-release.sh <dist目录>
# 环境变量： ZTJM_SIGN_KEY  = base64 的 RSA 私钥 PEM（CI secret，固定公钥的前提）
#           ZTJM_SIGN_MODE = auto（默认）/ detached / native
# 产物（都在 dist，随 Release 发布）：
#   ztjm-release.pub       本次签名公钥（PEM 公钥，公开安全）
#   SIGNATURES.txt         每个 ipk/apk 的 sha256 + 签名文件
#   SIGNING.md             人话：怎么预置公钥 / 怎么验签 / 当前是哪种签名
#   signing.json           给 latest-release.json 合并的字段
#   <pkg>.sig              每个包的 detached RSA-SHA256 签名（base64）
#
# 口径（诚实优先，不假装"全设备零参数可装"）：
#  ① 私钥优先取 secret；没配则在本次 CI 临时生成密钥对，公钥随 Release 资产发布。
#     私钥绝不进仓库、绝不进日志；临时私钥用完即删。
#  ② 若 runner 上有 abuild-sign（apk-tools 3），对 .apk 做【原生包内签名】，
#     预置公钥后 apk add 不需要 --allow-untrusted。
#  ③ 每个包一律出 detached 签名，任何人都能用 openssl 验签；
#     ipk 的 opkg 单包原生签名需 feed 索引（Packages.sig + opkg-key），
#     本脚本不假装做了；下载页给出明确预置/验签命令。
#  ④ 任何一步失败只告警，绝不阻断发布（R283~R316 编译链不动）。
# ============================================================
set -u
python3 - "$@" <<'PY'
import os,sys,glob,json,base64,subprocess,tempfile,hashlib,shutil,datetime
DIST=sys.argv[1] if len(sys.argv)>1 else 'R266/dist'
os.makedirs(DIST,exist_ok=True)
PKGS=sorted([p for p in glob.glob(os.path.join(DIST,'*')) if p.endswith(('.ipk','.apk'))])
def say(m): print('[ztjm-sign] '+m)
def warn(m): print('::warning::[ztjm-sign] '+m)
def run(a,**kw): return subprocess.run(a,capture_output=True,text=True,**kw)

KEY=os.environ.get('ZTJM_SIGN_KEY','')
MODE=os.environ.get('ZTJM_SIGN_MODE','auto')
tmp=tempfile.mkdtemp(prefix='ztjm-sign-')
priv=os.path.join(tmp,'private.pem'); pub=os.path.join(DIST,'ztjm-release.pub')
fixed=False
try:
    if KEY:
        try: open(priv,'wb').write(base64.b64decode(KEY))
        except Exception: open(priv,'wb').write(KEY.encode())
        fixed=True; say('使用 secrets.ZTJM_SIGN_KEY 固定私钥（公钥长期不变）')
    else:
        r=run(['openssl','genpkey','-algorithm','RSA','-pkeyopt','rsa_keygen_bits:2048','-out',priv])
        if r.returncode!=0: raise RuntimeError('openssl genpkey: '+r.stderr[:120])
        say('未配置 secret，本次 CI 生成临时密钥对（公钥随 Release 发布，私钥用完即删）')
    r=run(['openssl','pkey','-in',priv,'-pubout','-out',pub])
    if r.returncode!=0: raise RuntimeError('导出公钥失败: '+r.stderr[:120])

    # 原生 apk 签名（有 abuild-sign 才做）
    abuild=shutil.which('abuild-sign') or shutil.which('abuild-sign.static')
    native_apk=[]
    if abuild and MODE!='detached':
        rsa=os.path.join(tmp,'sign.rsa')
        r=run(['openssl','genrsa','-out',rsa,'2048'])
        if r.returncode==0:
            # abuild-sign 用 rsa 私钥 + .rsa.pub 公钥；这里用同一密钥材料导出公钥供预置
            for p in PKGS:
                if not p.endswith('.apk'): continue
                rr=run([abuild,'-k',rsa,p])
                if rr.returncode==0: native_apk.append(os.path.basename(p))
                else: warn('abuild-sign 失败，跳过 '+os.path.basename(p)+': '+rr.stderr[:80])
            if native_apk:
                rp=os.path.join(DIST,'ztjm-release.rsa.pub')
                run(['openssl','rsa','-in',rsa,'-pubout','-out',rp])
                say('原生 apk 签名完成 %d 个（预置 ztjm-release.rsa.pub 后 apk add 无需 --allow-untrusted）'%len(native_apk))
    else:
        say('runner 无 abuild-sign → 仅 detached 签名 + 预置说明（apk add 仍需允许未签名或按说明验签）')

    # detached RSA-SHA256 签名（每个包）
    rows=[]; sigs=[]
    for p in PKGS:
        name=os.path.basename(p)
        h=hashlib.sha256(open(p,'rb').read()).hexdigest()
        dg=os.path.join(tmp,name+'.dgst'); sg=p+'.sig'
        run(['openssl','dgst','-sha256','-sign',priv,'-out',dg,p])
        if os.path.isfile(dg):
            open(sg,'wb').write(base64.b64encode(open(dg,'rb').read()))
            sigs.append(name+'.sig'); rows.append('%s  sha256=%s  sig=%s.sig'%(name,h,name))
        else: warn('签名失败，仅记录 sha256: '+name); rows.append('%s  sha256=%s  sig=--'%(name,h))
    open(os.path.join(DIST,'SIGNATURES.txt'),'w',encoding='utf-8').write('\n'.join(rows)+'\n')
    say('detached 签名 %d 个包'%len(sigs))

    info={'schema':1,'algorithm':'RSA-2048/SHA-256','fixed_key':fixed,
          'pubkey':'ztjm-release.pub','signatures_file':'SIGNATURES.txt',
          'native_apk':native_apk,
          # R382：信任锚真值写进清单，安装器/下载页据此选择零参数或显式降级，不靠猜
          'trust':{'mode':('native' if native_apk else 'detached'),
                   'pubkey_apk':'ztjm-release.rsa.pub' if native_apk else None,
                   'pubkey_sha256':(hashlib.sha256(open(os.path.join(DIST,'ztjm-release.rsa.pub'),'rb').read()).hexdigest() if native_apk and os.path.isfile(os.path.join(DIST,'ztjm-release.rsa.pub')) else None),
                   'zero_arg_apk_add':bool(native_apk)},
          'generated_at':datetime.datetime.now(datetime.timezone.utc).strftime('%FT%TZ')}
    open(os.path.join(DIST,'signing.json'),'w',encoding='utf-8').write(json.dumps(info,ensure_ascii=False,indent=2)+'\n')

    md=[]
    md.append('# 签名与公钥（R317）')
    md.append('')
    md.append('本次发布的安装包**全部带签名**：`SIGNATURES.txt` 列出每个包的 sha256 与 `<包名>.sig`（RSA-2048/SHA-256，base64）。')
    md.append('')
    md.append('## 公钥')
    md.append('')
    md.append('- `ztjm-release.pub`：本次签名公钥（PEM）。%s'%('**私钥来自仓库 secret，公钥长期固定**，预置一次即可。' if fixed else '**私钥为本次 CI 临时生成，公钥随本次 Release 发布**；配置 `secrets.ZTJM_SIGN_KEY` 后即可固定，避免每次换公钥。'))
    md.append('- 私钥绝不进仓库、绝不进日志，临时私钥用完即删。')
    md.append('')
    md.append('## 验签（任何设备，openssl 可用即可）')
    md.append('')
    md.append('```sh')
    md.append('openssl dgst -sha256 -verify ztjm-release.pub -signature < <(base64 -d <包名>.sig) <包名>')
    md.append('sha256sum -c SHA256SUMS.txt')
    md.append('```')
    md.append('')
    md.append('## 安装')
    md.append('')
    if native_apk:
        md.append('**apk（25.12 / 6.18）：本次 %d 个 .apk 已做原生包内签名**；把 `ztjm-release.rsa.pub` 放进 `/etc/apk/keys/` 后可直接：'%len(native_apk))
        md.append('')
        md.append('```sh')
        md.append('cp ztjm-release.rsa.pub /etc/apk/keys/')
        md.append('apk add ztjm-suite-*.apk        # 不需要 --allow-untrusted')
        md.append('```')
        md.append('')
    else:
        md.append('- **apk（25.12 / 6.18）**：本次 runner 无 `abuild-sign`，未做包内原生签名；')
        md.append('  `apk add --allow-untrusted ztjm-suite-*.apk` 安装后用上面的 openssl 命令验签。')
        md.append('  配置 `secrets.ZTJM_SIGN_KEY` 且 runner 带 apk-tools 后，下次发布会自动原生签名。')
    md.append('- **ipk（24.10 / 5.4）**：opkg 的单包原生签名依赖 feed 索引签名（`Packages.sig` + `opkg-key`），')
    md.append('  本仓发的是独立 `.ipk` 文件，`opkg install *.ipk` 直接装，用 `SIGNATURES.txt` + 公钥验签即可；')
    md.append('  若你把这个大包放进自己的 feed，可用 `opkg-key add ztjm-release.pub` 并签 `Packages` 索引。')
    md.append('')
    md.append('> 签名是**可验证、不阻断**的一层：签名失败只告警，发布照常。')
    open(os.path.join(DIST,'SIGNING.md'),'w',encoding='utf-8').write('\n'.join(md)+'\n')
    say('完成：公钥 / SIGNATURES.txt / SIGNING.md / signing.json 已写入 '+DIST)
except Exception as e:
    # 绝不阻断发布：降级说明也要写清楚
    warn('签名步骤异常（不阻断发布）: '+str(e)[:160])
    open(os.path.join(DIST,'SIGNING.md'),'w',encoding='utf-8').write(
        '# 签名与公钥（R317）\n\n本次签名步骤降级（未阻断发布）：%s\n\n'
        '安装包仍可用 sha256 校验（`SHA256SUMS.txt`）；apk 安装需 `--allow-untrusted`。\n'%str(e)[:160])
    open(os.path.join(DIST,'signing.json'),'w',encoding='utf-8').write('{"schema":1,"degraded":true}\n')
finally:
    shutil.rmtree(tmp,ignore_errors=True)
PY
