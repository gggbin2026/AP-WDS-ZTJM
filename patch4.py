# -*- coding: utf-8 -*-
"""R238 终版：以用户裁图(1056x260)为底逐像素精修，再2.5x高质量放大成高清。
只擦文字小块，不碰卡片边框/背景。"""
from PIL import Image, ImageDraw, ImageFont
FB="/usr/share/fonts/truetype/wqy/wqy-microhei.ttc"
S=2.5
G="#2ECC71"; Y="#F1C40F"; R="#E74C3C"; KEY="#8FA8C8"; VAL="#C8D6E5"
LF=(14,30,46); RF=(20,38,53)
def F(sz): return ImageFont.truetype(FB,int(round(sz)))
YS=[179,207,235,263,291,319,347]
KX={"L":76,"R":790}; VX={"L":228,"R":942}; BAR={"L":(432,288,520,302),"R":(1146,288,1234,302)}
WIPE={"L":[(66,168,712,354),(218,168,712,354),(424,280,712,310),(66,104,712,140)],
      "R":[(780,168,1440,354),(932,168,1440,354),(1138,280,1440,310),(780,104,1440,140)]}
sig=lambda d: G if d>=-67 else (Y if d>=-75 else R)
LEFT=[("主机名","rss-main"),("型号","UBNT R150 - NSS（估算）"),("IP · MAC","172.10.10.241 / 49-26-5A-33-22-06"),
      ("连接速率","1200 Mbps · 80MHz"),("信号值",-63),("连接时长","2天5小时12分"),("坐标","39.1300°N, 117.2000°E · 海拔 12 m")]
RIGHT=[("主机名","rss-remote-02"),("型号","UBNT R150 - NSS"),("IP · MAC","172.10.100.241 / 49-26-5A-33-22-06"),
       ("连接速率","1200 Mbps · 80MHz"),("信号值",-58),("连接时长","2天6小时51分"),("坐标","39.1342°N, 117.2067°E · 海拔 15 m")]
def work(img,cli):
    d=ImageDraw.Draw(img)
    d.rectangle([1150,12,1420,56],fill=(15,33,50)); d.rectangle([20,12,360,56],fill=(15,33,50))
    d.text((1272,34),"2026-12-17 09:34:12",font=F(17),fill=VAL,anchor="mm")
    d.text((40,34),"WDS客户端模式" if cli else "WDS主端模式",font=F(17),fill="#FFFFFF",anchor="lm")
    for s,rows in (("L",LEFT),("R",RIGHT)):
        for (a,b,c,e) in WIPE[s]: d.rectangle([a,b,c,e],fill=LF if s=="L" else RF)
        for (k,v),y in zip(rows,YS):
            d.text((KX[s],y),k,font=F(22),fill=KEY,anchor="lm")
            if k=="信号值":
                c0=sig(v); bx=BAR[s]; top, bot=y-15, y+15
                d.rounded_rectangle([bx[0],top,bx[2],bot],radius=3,fill="#1B3A5C")
                w=bx[0]+int((bx[2]-bx[0])*min(1,(100+abs(v))/70.0))
                d.rounded_rectangle([bx[0],top,w,bot],radius=3,fill=c0)
                d.text((bx[2]+14,y),f"{v} dBm",font=F(21),fill=c0,anchor="lm")
            else:
                d.text((VX[s],y),v,font=F(22),fill=VAL,anchor="lm")
    d.text((76,122),"本端（WDS 客户端）" if cli else "本端（WDS 主）",font=F(23),fill="#FFFFFF",anchor="lm")
    d.text((790,122),"对等（WDS 主 · 已连接）" if cli else "对等（WDS 客户端 · 已连接）",font=F(23),fill=G,anchor="lm")
    return img
def hd(im):
    W,H=im.size; im=im.resize((2640,650),Image.LANCZOS)
    px=im.load()
    for y in range(im.size[1]):
        for x in range(im.size[0]):
            r,g,b=px[x,y]
            if abs(r-14)<3 and abs(g-30)<3 and abs(b-46)<3: px[x,y]=(16,33,50)
    return im
def light(im):
    im=im.resize((2640,650),Image.LANCZOS); px=im.load()
    for y in range(im.size[1]):
        for x in range(im.size[0]):
            r,g,b=px[x,y]
            if r<40 and g<50 and b<70: px[x,y]=(255,255,255)
            elif 40<=r<85 and 70<=g<115 and b>=90: px[x,y]=(244,246,249)
            elif 85<=r<135 and 110<=g<155 and b>=135: px[x,y]=(214,221,230)
    return im
src="/data/inputs/4f444f02-824a-4dd7-bf7b-e4ea00ef5c68_2a820c90.png"
a=work(Image.open(src).convert("RGB"),False); b=work(Image.open(src).convert("RGB"),True)
hd(a).save("shots/R238-wds主-dark.png",dpi=(144,144)); hd(b).save("shots/R238-wds客-dark.png",dpi=(144,144))
light(a).save("shots/R238-wds主-light.png",dpi=(144,144)); light(b).save("shots/R238-wds客-light.png",dpi=(144,144))
a.save("shots/标准清晰度-主.png"); print("ok", Image.open("shots/R238-wds主-dark.png").size)
