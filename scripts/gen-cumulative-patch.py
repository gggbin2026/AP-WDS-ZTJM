#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""R356 · 累计补丁生成器（唯一补丁包入口）
读 scripts/patch-ledger.json → 找已上传全包基线 → diff(基线, 当前轮) 的全部改动+新增，
打成**一个**累计补丁 zip（相对路径覆盖即可等价于逐轮打完），并在包内写 PATCH-INDEX.md：
核验结果、未提交轮次提示、文件清单、删除项说明、用法。
不再为每一轮单独产出补丁 zip。
"""
import os,sys,json,hashlib,zipfile,subprocess,tempfile,shutil,glob

# R431：出包前先刷新更新快报与完整历轮，保证「每次更新都更新」并随本包交付
try:
    subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)),'gen-update-digest.py')],
                   check=True, capture_output=True)
except Exception as e:
    print('[cumulative] 更新快报生成失败: %s'%e,file=sys.stderr); sys.exit(1)

WS='/data/workspace'
R=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # 当前轮仓库根
LED=os.path.join(R,'scripts','patch-ledger.json')
d=json.load(open(LED,encoding='utf-8'))
round_now=os.path.basename(R).upper()   # 基线目录轮次（台账/基线逻辑用），r405 -> R405
# R410 命名消歧：累计包标签跟随唯一日志的最新补记轮次，不再永远停在基线目录名。
# 背景：R405 架构重构后 R406~R410 都在同一工作树「就地补记」并重出同一个累计包，
# 包名却一直写「累计至R405」，容易被误读成补丁版本停在 R405 / 该升到 R406。
# 目录名仍作台账轮次（round_now），标签单独用 label_round，两者互不套用。
label_round=round_now
try:
    import re as _re
    _rs=_re.findall(r'^## (R\d+)\b', open(os.path.join(R,'修改日志.md'),encoding='utf-8').read(), _re.M)
    if _rs: label_round=max(_rs, key=lambda x:int(x[1:]))
except Exception: pass
base_round=d['baseline_round']
BASE=os.path.join(WS,base_round.lower())
if not os.path.isdir(BASE):
    print('[cumulative] 基线目录不存在: '+BASE,file=sys.stderr); sys.exit(1)

def walk(root):
    return sorted(os.path.relpath(os.path.join(dp,f),root)
                  for dp,_,fn in os.walk(root) for f in fn)
cur=walk(R); old=walk(BASE)
changed=sorted(f for f in cur if f in old and open(os.path.join(R,f),'rb').read()!=open(os.path.join(BASE,f),'rb').read())
added=sorted(f for f in cur if f not in old)
deleted=sorted(f for f in old if f not in cur)
# R365：线上核验出的"内容与清单不符"文件（含历史 404 截图）也强制纳入本唯一累计包，
# 用户一次覆盖后 sha256sum -c 即全过；以台账 force_include 为真值，不写死轮次。
force=sorted(f for f in d.get('force_include',[]) if os.path.isfile(os.path.join(R,f)))
files=sorted(set(changed+added+force))

pending=[x for x in d['rounds'] if not x.get('uploaded',False) and x['round']!=round_now]
included=[x['round'] for x in pending]+[label_round]
hint=d.get('cumulative_hint','')
# R427：note 与核验文案必须反映「真正的未提交轮次」，不再残留历史 R381。
# pending 来自台账 uploaded 真值（排除当前轮 round_now）；用户确认已提交后即为空。
if pending:
    verify='已核验台账：%s 共 %d 个补丁包未提交（%s）。本次累计补丁已把这些轮次与 %s 的改动一并叠加，只传本次这一个补丁包即可，不需要再单独传前几次。'%(
        '、'.join(x['round'] for x in pending),len(pending),
        '、'.join(x['patch'] for x in pending),label_round)
else:
    verify='已核验台账：此前补丁包均已提交，前轮未提交轮次为 0（当前轮 %s 的累计包即本次交付物）。'%label_round
# 基线保守保留时，包内始终是基线→现行的全量 diff，不能说成「只含本轮改动」。
verify+=' 基线 %s 保守未推进，包内仍是基线到当前轮的全部累计改动，用于一次性覆盖；已提交轮次不再在包名里单列。'%base_round

IDX='''# 累计补丁包 · %s（唯一补丁交付物）

## 核验结果
%s

> %s

## 口径
- 基线：`%s`（最后一次已上传全包对应轮次）→ 当前轮：`%s`
- 累计 = diff(基线, 当前轮) 的 **%d 个改动 + %d 个新增**，另叠加线上不符项强制补齐（见下），按 zip 内相对路径覆盖到系统/仓库即可，**等价于把前几次未上传补丁逐轮打完**。
- **编号口径**：标签里的 `%s` = 唯一日志的最新补记轮次（R406~R410 为 R405 架构后的就地补记，已随本包一并叠加）；台账轮次 `%s` = 基线工作目录名，仅用于 diff 基线，不是补丁版本。包版本是 Makefile 的 `PKG_VERSION`（编译时由自动版本号改写 / Release tag `v1.0.x`）；6.18 仓「R406 六段式」是**固件镜像命名轮次**，与本包标签互不套用。
- 包内只有仓库真实文件 + 本索引 + `先看我-上传说明.txt`（一页简短介绍）；无每轮单独小补丁、无嵌套 zip。
- **R427 未提交状态口径**：包名里的"含xxx未提交"只对台账 `uploaded=false` 的**前轮**轮次生效；用户确认已提交后即不再单列。基线保守未推进时，包内仍是基线到现行全量累计，用于一次性覆盖，不是只含本轮改动。
- 上传状态以台账 `scripts/patch-ledger.json` 为准：用户确认上传后用 `--mark-uploaded <轮次>` 推进；本环境无法查询线上真实上传，未确认即按"未提交"保守叠加。

## 改动文件
```
%s
```

## 新增文件
```
%s
```

## 线上不符项强制补齐（R365）
以下文件与线上清单 sha 不符或线上缺失，本包一并带上，覆盖后 `sha256sum -c` 全过：
```
%s
```

## 删除项（累计补丁不删文件，供核对）
```
%s
```

## 用法
**只把本 zip 内文件按相对路径覆盖上传一次即可**；全包仍可单独用于清空重建。完成后可调
`python3 scripts/gen-cumulative-patch.py --mark-uploaded %s` 把台账推进到本轮，
下次累计补丁从本轮重新开始算。
'''%(label_round,verify,hint,base_round,label_round,len(changed),len(added),label_round,round_now,
     '\n'.join(changed) or '（无）','\n'.join(added) or '（无）','\n'.join(force) or '（无）',
     '\n'.join(deleted) or '（无）',round_now)

# R427：每次出包自动生成一页简短介绍（不进仓库、不进 diff），回答「包含哪些 / 传哪些」。
GUIDE='''先看我 · 累计补丁包上传说明（累计至%s）

【这是什么】
主题仓唯一累计补丁包。把基线 %s 到现行 %s 的全部改动叠在一个 zip 里，
传这一个就等价于把前几次补丁逐轮打完；不要另传历史小补丁。

【包含哪些】
- 改动 %d 个文件（同名覆盖）
- 新增 %d 个文件
- 线上不符项强制补齐 %d 个
- 说明 2 个：PATCH-INDEX.md（详细清单与用法）、本文件
共 %d 项；无每轮单独小补丁、无嵌套 zip。
现行口径：每内核三模式主题包、配置全归固件仓；本轮只改台账 / 出包生成器 / 护栏 / 消歧，
装机 11 文件与 release.yml 零改动。

【传哪些文件】
只传这一个 zip：解压后把包内全部文件按相对路径覆盖上传到主题仓同名路径。
不要只挑部分文件，也不要拿旧累计包混传。详细说明见包内 PATCH-INDEX.md。

【传完做什么】
推 v* 重跑编译；两固件仓文件零改动。

【注意】
前轮未提交轮次：%d（台账真值，已提交轮次不再写进包名）。
基线 %s 保守保留，包内是基线到现行全量累计，用于一次性覆盖，不是只含本轮改动。
'''%(label_round,base_round,label_round,len(changed),len(added),len(force),len(files)+2,
     len(pending),base_round)

def exe(p):
    if p.endswith(('.sh','.cgi')): return True
    for k in ('/usr/sbin/','/usr/bin/','/usr/libexec/','/etc/init.d/','/etc/uci-defaults/','/www/cgi-bin/','/lib/upgrade/keep.d/','/nwrt/scripts/ci/'):
        if k in p: return True
    return p.endswith(('ztjm-update','ztjm-role','ztjm-data','rpcd/ztjm'))

def name(out,kind,note):
    return subprocess.run(['sh',os.path.join(R,'scripts','package-name.sh'),
                           '--file',out,'--kind',kind,'--note',note,'--apply'],
                          capture_output=True,text=True,check=True).stdout.strip()

def main():
    if len(sys.argv)>1 and sys.argv[1]=='--mark-uploaded':
        rd=sys.argv[2]
        for x in d['rounds']:
            if x['round'].lower()==rd.lower() or (not x.get('uploaded',False)):
                x['uploaded']=True; x['status']='已提交（由累计补丁覆盖）'
        d['confirmed_uploaded_patch']=sorted(set(d['confirmed_uploaded_patch']+[rd]))
        d['baseline_round']=rd
        json.dump(d,open(LED,'w',encoding='utf-8'),ensure_ascii=False,indent=2)
        print('[cumulative] 已标记上传 %s，基线推进到 %s'%(rd,rd)); return
    T=tempfile.mkdtemp(prefix='ztjm-cum-',dir=WS)
    try:
        out=os.path.join(T,'cum.zip')
        with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED,compresslevel=9) as z:
            for f in files:
                zi=zipfile.ZipInfo(f); zi.external_attr=(0o755 if exe(f) else 0o644)<<16
                zi.flag_bits|=0x800; zi.compress_type=zipfile.ZIP_DEFLATED
                z.writestr(zi,open(os.path.join(R,f),'rb').read())
            zi=zipfile.ZipInfo('PATCH-INDEX.md'); zi.flag_bits|=0x800; zi.compress_type=zipfile.ZIP_DEFLATED
            z.writestr(zi,IDX.encode('utf-8'))
            zi=zipfile.ZipInfo('先看我-上传说明.txt'); zi.flag_bits|=0x800; zi.compress_type=zipfile.ZIP_DEFLATED
            z.writestr(zi,GUIDE.encode('utf-8'))
        # R427：note 反映台账真实未提交轮次；无前轮未提交时明确写「全已提交」，不残留历史 381。
        note=('累计至'+label_round+'含'+''.join(x['round'].replace('R','') for x in pending)+'未提交') if pending else ('累计至'+label_round+'前轮全已提交')
        nm=name(out,'累计补丁包',note)
        dst=os.path.join(WS,nm)
        if os.path.exists(dst): os.remove(dst)
        shutil.copyfile(os.path.join(os.path.dirname(out),nm),dst)
        # 台账只登记历史各轮单独补丁，不追加本轮累计包名（避免包内台账与最终台账自指不一致）。
        # 始终只保留最后一个累计补丁包：清掉同目录旧的累计包（历史小补丁 zip 不动，仅作核验依据）。
        for _old in glob.glob(os.path.join(WS,'ZTZM-累计补丁包-*.zip')):
            if os.path.basename(_old)!=nm: os.remove(_old)
        print('[cumulative] '+verify)
        print('[cumulative] 包: '+nm)
        print('[cumulative] 改动 %d / 新增 %d / 删除 %d / 累计 %d 轮'%(
            len(changed),len(added),len(deleted),len(included)))
        print('[cumulative] 前轮未提交轮次 %d，包内已附「先看我-上传说明.txt」'%len(pending))
        print('--- 简短介绍 ---')
        print(GUIDE.rstrip())
        print('--- 介绍结束 ---')
        # 供出包脚本读取
        open(os.path.join(WS,'.cum-name'),'w',encoding='utf-8').write(nm)
    finally:
        shutil.rmtree(T,ignore_errors=True)

if __name__=='__main__': main()
