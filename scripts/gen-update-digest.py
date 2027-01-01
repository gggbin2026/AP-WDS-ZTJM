#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""R431 · 更新快报生成器（主页面 + 下载页 + 完整历史的唯一真值源）
从唯一日志 修改日志.md 抽「最近两轮修复了什么」，生成：
  · README.md 的 <!-- UPDATE-DIGEST:BEGIN/END --> 区块（最近两次更新，言简意赅）
  · docs/更新快报.md（同两轮，供下载页生成器读取，不解析 README）
  · docs/更新日志-完整历史.md（全部历轮标题 + 每轮一句，随每次累计包更新）
每次出累计包前由 gen-cumulative-patch.py 调用，保证「每次更新都刷新」。
只读日志、只写上述三个产物，不改配置、不联网、不编造内容。
"""
import os,re,pathlib

R=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOG=pathlib.Path(R,'修改日志.md').read_text(encoding='utf-8',errors='replace')
HEAD=re.compile(r'^## (R\d+)[^\n]*$',re.M)
ms=list(HEAD.finditer(LOG))
# 唯一日志不是全文倒序：开头是 R405/R406 基础段，补记按轮次倒序追加。
# 因此「最近两轮」按 R 编号降序取，不按文件出现顺序（防把 R405 当成本次）。
starts=[m.start() for m in ms]
def end_of(i):
    later=[s for s in starts if s>starts[i]]
    return min(later) if later else len(LOG)
def section(i): return LOG[starts[i]:end_of(i)]
def rid(i): return ms[i].group(1)
def num(i): return int(ms[i].group(1)[1:])
def title(i):
    t=ms[i].group(0)[3:].strip()
    parts=[x.strip() for x in t.split('·')]
    return parts[-1] if len(parts)>1 else t
order=sorted(range(len(ms)),key=lambda i:(-num(i),i))
# 每轮只取一段（同编号多段时取编号降序后最靠前那段）
seen=set(); rounds=[]
for i in order:
    if rid(i) in seen: continue
    seen.add(rid(i)); rounds.append(i)

def clean(s):
    s=re.sub(r'\*\*','',s); s=re.sub(r'`([^`]*)`',r'\1',s)
    s=re.sub(r'\s+',' ',s).strip()
    return s.rstrip('。;；')

# 技术行不进「修复了什么」：护栏/桩/自检/动作/消歧等都不是用户要的"修复了什么"
SKIP=('实测','护栏','不变量','边界','断言','桩','逐字节','sha256','自检','校验',
      '动作','只传','消歧','口径同步','全仓消歧','意见单','第 1','真桩','实桩','同步 R')
def points(i,limit=3,width=88):
    out=[]
    for line in section(i).splitlines():
        t=line.strip()
        if not t.startswith('- '): continue
        c=clean(t[2:])
        if any(k in c[:26] for k in SKIP): continue
        if len(c)<10 or c.endswith(('：',':')): continue
        # 需求复述不是「修复了什么」，整条跳过（在剥掉"用户铁律："前缀之前判断）
        if c.startswith(('用户','要保证','输入：','需求','这轮')): continue
        if '：' in c[:24]: c=c.split('：',1)[1].strip()
        c=c[:width]+('…' if len(c)>width else '')
        if c and c not in out: out.append(c)
        if len(out)>=limit: break
    return out or ['文档与流水线维护，界面与安装包内容不变。']

VERBS=('核出','修掉','新增','删除','改为','修','收敛','落地','补齐','精简','替换','统一','移出','根修','生成','只列')
def one_line(i):
    cands=points(i,limit=3)
    pick=next((c for c in cands if any(v in c[:34] for v in VERBS)),cands[0])
    return pick[:72]+('…' if len(pick)>72 else '')
def digest_lines():
    L=['## 最近两次更新（只列修复了什么）','']
    for lab,i in [('本次',rounds[0]),('上一次',rounds[1] if len(rounds)>1 else rounds[0])]:
        L.append('- **%s %s · %s**：%s'%(lab,rid(i),clean(title(i)),one_line(i)))
    L+=['', '> 完整历轮见 `docs/更新日志-完整历史.md`（随每次累计包更新）；逐行日志见 `修改日志.md`。']
    return '\n'.join(L)+'\n'

# 1) README 区块替换
B='<!-- UPDATE-DIGEST:BEGIN -->'; E='<!-- UPDATE-DIGEST:END -->'
p=pathlib.Path(R,'README.md'); s=p.read_text(encoding='utf-8')
block=B+'\n'+digest_lines()+'\n'+E
if B in s and E in s:
    s=s[:s.index(B)]+block+s[s.index(E)+len(E):]
else:
    s=s.replace('\n> [!IMPORTANT]','\n'+block+'\n> [!IMPORTANT]',1)
p.write_text(s,encoding='utf-8')

# 2) 更新快报（两轮，下载页读它）
pathlib.Path(R,'docs','更新快报.md').write_text(
    '# 更新快报（最近两次更新）\n\n'+digest_lines()+
    '\n> 本文件由 `scripts/gen-update-digest.py` 从唯一日志自动生成，每次出累计包前刷新。\n',encoding='utf-8')

# 3) 完整历轮（不重要但可追溯，单独一个文件，随包更新）
L=['# 更新日志 · 完整历轮（单独归档）','',
   '> 主页面与下载页只显示最近两次更新；本文件保存全部轮次的标题与一句摘要，',
   '> 由 `scripts/gen-update-digest.py` 从唯一日志 `修改日志.md` 自动生成，**每次出累计包时刷新并随包交付**。','',
   '逐行完整正文见 `修改日志.md`。','']
for i in reversed(rounds):
    cands=points(i,limit=1,width=110)
    one=cands[0] if cands and cands[0]!='文档与流水线维护，界面与安装包内容不变。' else '（详见唯一日志 `修改日志.md`）'
    L.append('- **%s · %s** — %s'%(rid(i),clean(title(i)),one))
L.append('')
pathlib.Path(R,'docs','更新日志-完整历史.md').write_text('\n'.join(L),encoding='utf-8')
print('[digest] 最近两轮：%s / %s；完整历轮 %d 段'%(rid(rounds[0]),rid(rounds[1]) if len(rounds)>1 else '-',len(rounds)))
