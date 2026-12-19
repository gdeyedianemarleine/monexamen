"""Rebuild original silent school animations: python3 ops/capsules.py.

Requires Python 3.11+, Pillow and FFmpeg with libx264. Uses the bundled fonts.
"""
from functools import lru_cache
from math import atan2, cos, sin
from pathlib import Path
from random import Random
import subprocess
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "web/media"
W, H, FPS, SECONDS = 1280, 720, 24, 24
WHITE, MINT, GOLD, ICE = "#f6f8ff", "#62f9cf", "#ffc26f", "#bec9ef"
PURPLE, GRID, INDIGO = "#ac96ff", "#263654", "#1e2147"
LABELS = {
    "tir": ("BAC", "Physique", "Le vol d’une balle"),
    "tangente": ("BAC", "Mathématiques", "De la sécante à la tangente"),
    "proportion": ("BEPC", "Mathématiques", "Le prix est-il proportionnel ?"),
}
CAPTIONS = {
    "tir": [
        ("Au départ, la balle avance et monte.", "Sans frottements, la pesanteur agit uniquement vers le bas."),
        ("Au sommet, la vitesse verticale est nulle.", "La balle avance encore à 6 m/s. Sa hauteur maximale vaut 5 m."),
        ("La balle redescend et retrouve son niveau de départ.", "Dans ce modèle, la montée et la descente durent chacune 1 s."),
        ("La portée est la distance horizontale parcourue.", "Multiplie la vitesse horizontale par la durée du vol : 6 × 2 = 12 m."),
    ],
    "tangente": [
        ("Une sécante passe par deux points de la courbe.", "Sa pente est la variation de y divisée par la variation de x."),
        ("Le point B se rapproche de A.", "On note h la différence des abscisses. Le point A reste fixe."),
        ("Quand h tend vers zéro, la pente tend vers 1.", "Cette limite est la dérivée en 1. On ne divise jamais par zéro."),
        ("La tangente passe par A et sa pente vaut 1.", "Sa droite monte d’une unité quand on avance d’une unité."),
    ],
    "proportion": [
        ("Un cahier coûte 250 F CFA.", "On achète des cahiers identiques, sans frais fixes ni remise."),
        ("Trois cahiers coûtent trois fois le prix d’un cahier.", "Pour calculer le total, multiplie la quantité par 250."),
        ("Le prix par cahier reste constant.", "Vérifie le quotient : 1 250 ÷ 5 = 250, comme 750 ÷ 3 = 250."),
        ("Et pour six cahiers ?", "On peut doubler le prix de trois cahiers ou multiplier 250 par six."),
    ],
}


@lru_cache(None)
def font(size, weight):
    name = {"b": "Roboto-Bold", "r": "Roboto-Regular", "m": "DejaVuSans"}[weight]
    return ImageFont.truetype(str(ROOT / f"mobile/assets/fonts/{name}.ttf"), size)


def txt(x, y, text, size=26, col=WHITE, weight="b", align="l", width=None):
    while width and pen.textlength(text, font=font(size, weight)) > width:
        size -= 1
    pen.text((x, y), text, col, font=font(size, weight), anchor=align + "m")


def box(x, y, w, h, fill, outline=None, r=16):
    pen.rounded_rectangle((x, y, x + w, y + h), r, fill, outline, width=2)


def dot(x, y, r, color):
    pen.ellipse((x - r, y - r, x + r, y + r), fill=color)


def line(x, y, u, v, col, w=2):
    pen.line((x, y, u, v), col, w)


def arrow(x, y, u, v, color, w=4):
    angle = atan2(v-y, u-x)
    line(x, y, u, v, color, w)
    pen.polygon([(u, v)] + [(u - 3*w*cos(angle+a), v - 3*w*sin(angle+a))
                            for a in (0.49, -0.49)], color)


def progress(t, start, end):
    return max(0, min(1, (t - start)/(end - start)))


def ease(t, start, end):
    x = progress(t, start, end)
    return x*x*(3 - 2*x)


def num(x, digits=1):
    return f"{x:.{digits}f}".replace(".", ",").replace("-", "−")


def base(key):
    global pen
    im = Image.new("RGB", (W, H))
    pen = ImageDraw.Draw(im)
    for y in range(H):
        line(0, y, W, y, (13 + y//120, 16, 37 + y//45), 1)
    rng = Random(2026)
    for _ in range(270):
        dot(rng.randrange(W), rng.randrange(H), rng.choice([0.4, 1]), "#3a3962")
    level, subject, title = LABELS[key]
    box(52, 34, 62, 62, "#6746f6", r=19)
    pen.arc((64, 47, 101, 83), 24, 330, MINT, 4)
    dot(83, 65, 6, WHITE)
    dot(100, 58, 4, GOLD)
    txt(136, 42, f"MISSION   /   {subject.upper()}", 19, MINT)
    txt(135, 87, title, 44)
    box(1112, 42, 112, 45, INDIGO, "#534e94", 23)
    txt(1168, 65, level, 23, WHITE, "b", "m")
    box(52, 132, 756, 395, "#101b34", "#2e395d", 25)
    box(830, 132, 396, 395, INDIGO, "#393c6d", 25)
    for j in range(4):
        box(52+j*297, 672, 282, 6, "#34355b", r=3)
    return im


def sidebar(label, pairs, result, value):
    txt(860, 174, label.upper(), 20, MINT)
    line(860, 201, 1195, 201, "#40446b")
    for i, (name, expression) in enumerate(pairs):
        y = 233+i*87
        txt(860, y, name, 21, ICE, "r")
        txt(860, y+37, expression, 29, WHITE, "m", width=335)
    box(850, 402, 356, 103, "#303268", r=16)
    txt(870, 429, result, 20, ICE)
    txt(870, 470, value, 34, GOLD, "b", width=318)


def tir(t, phase):
    # In physical time: initial velocity (6, 10) m/s and g = 10 m/s².
    sec = progress(t, 1, 6) + progress(t, 12, 17)
    px = lambda x: 119+48*x
    py = lambda y: 428-48*y
    def point(s):
        return px(6*s), py(10*s-5*s*s)
    for i in range(13):
        line(px(i), 165, px(i), 428, GRID, 1)
        if i % 2 == 0:
            txt(px(i), 451, str(i), 19, ICE, "r", "m")
    for i in range(6):
        line(119, py(i), 750, py(i), GRID, 1)
        if i:
            txt(100, py(i), str(i), 19, ICE, "r", "r")
    arrow(119, 428, 759, 428, ICE, 3)
    arrow(119, 428, 119, 149, ICE, 3)
    txt(141, 160, "Hauteur (m)", 18, ICE)
    txt(769, 489, "Distance (m)", 20, ICE, "r", "r")
    txt(119, 489, "Temps simulé", 19, ICE)
    txt(266, 489, f"{num(sec, 2)} s", 24, WHITE)
    for i in range(61):
        if i/30 > sec:
            dot(*point(i/30), 2, "#7267be")
    pts = [point(sec*j/128) for j in range(129)]
    pen.line(pts, MINT, 4, joint="curve")
    if phase >= 1:
        for i in range(12):
            line(407, 190+i*20, 407, 199+i*20, PURPLE, 2)
        txt(423, 299, "5 m", 24, PURPLE)
    if phase == 3:
        arrow(126, 387, 686, 387, GOLD, 4)
        arrow(686, 387, 126, 387, GOLD, 4)
        box(343, 366, 128, 42, "#263155")
        txt(407, 387, "12 m", 26, GOLD, "b", "m")
    x, y = point(sec)
    if phase < 3:
        arrow(x, y, x+60, y, MINT, 5)
        if abs(10-10*sec)>1.7:
            arrow(x, y, x, y-7*(10-10*sec), GOLD, 5)
    dot(x, y, 15, "#433153")
    dot(x, y, 12, "#e98539")
    dot(x-2, y-2, 10, GOLD)
    dot(x-5, y-5, 3, WHITE)
    labels = [
        ("Les vitesses", [("Horizontale, constante", "6 m/s"), ("Verticale au départ", "10 m/s")], "Pesanteur", "g = 10 m/s²"),
        ("Au sommet", [("Vitesse verticale", "10 − 10 × 1 = 0 m/s"), ("Hauteur", "10 × 1 − 5 × 1²")], "Hauteur maximale", "5 m à 1 s"),
        ("La descente", [("Position horizontale", "x(t) = 6t"), ("Hauteur", "y(t) = 10t − 5t²")], "Temps de vol", "1 s + 1 s = 2 s"),
        ("La portée", [("Durée totale", "2 s"), ("Vitesse horizontale", "6 m/s")], "Portée horizontale", "6 × 2 = 12 m"),
    ]
    sidebar(*labels[phase])


def tangente(t, phase):
    x = lambda u: 403+139*u
    y = lambda v: 459-139*v
    h = round((1 - 0.75*ease(t, 6, 11))*(1-ease(t, 12, 16)), 3)
    for i in range(-4, 5):
        line(x(i/2), 156, x(i/2), 489, GRID, 1)
        if i%2==0:
            txt(x(i/2)-7, 487, str(i//2), 18, ICE, "r", "m")
    for i in range(5):
        line(82, y(i/2), 774, y(i/2), GRID, 1)
        if i>0:
            txt(385, y(i/2), num(i/2), 18, ICE, "r", "r")
    arrow(78, y(0), 780, y(0), ICE, 3)
    arrow(x(0), 493, x(0), 145, ICE, 3)
    txt(763, 481, "x", 22, ICE)
    txt(422, 153, "y", 22, ICE)
    pts = [(x(i/100), y(i*i/20000)) for i in range(-207,208)]
    pen.line(pts, MINT, 4, joint="curve")
    box(151, 164, 168, 45, "#23334d")
    txt(235, 186, "f(x) = x²/2", 23, MINT, "m", "m")
    slope = 1+h/2
    def at(v):
        return (x(1+(v-0.5)/slope),y(v))
    line(*at(-0.22),*at(2.16), GOLD, 4)
    a, b = (x(1),y(0.5)),(x(1+h),y((1+h)**2/2))
    if h > 0.01 or phase==3:
        if phase==3:
            b = (x(2),y(1.5))
        line(*a,b[0],a[1],PURPLE,3)
        line(b[0],a[1],*b,PURPLE,3)
        if h>0.48 or phase==3:
            txt((a[0]+b[0])/2,a[1]+21,'1' if phase==3 else 'h',21,PURPLE,'b','m')
            txt(b[0]+14,(a[1]+b[1])/2,'1' if phase==3 else 'Δy',21,PURPLE,'m')
        dot(*b,8,GOLD)
        if h>0.25:
            txt(b[0]+16,b[1]-15,"B",24,GOLD)
    dot(*a,10,WHITE)
    dot(*a,6,"#6746f6")
    txt(a[0]-19,a[1]-17,"A",24,WHITE,"b","r")
    labels=[
        ("Deux points", [("A sur la courbe", "A(1 ; 0,5)"), ("B sur la courbe","B(2 ; 2)")], "Pente de la sécante", "(2 − 0,5) ÷ (2 − 1) = 1,5"),
        ("Deux points proches", [("Écart des abscisses", "h = "+num(h,3)), ("Pente","[f(1+h) − f(1)] / h")], "Après développement", "1 + h/2 ≈ "+num(slope,3)),
        ("Passage à la limite",[("Pour h non nul", "1 + h/2"),("Quand h tend vers 0", "1 + h/2 → 1")], "Dérivée en 1", "f′(1) = 1"),
        ("En A(1 ; 0,5)", [("Équation de la tangente","y = f(1) + f′(1)(x−1)"),("Remplaçons les valeurs", "y = 0,5 + 1 × (x−1)")], "Forme réduite", "y = x − 0,5"),
    ]
    sidebar(*labels[phase])


def notebook(x,y,i):
    color=("#5c56da","#198c83","#b96c45")[i%3]
    box(x+4,y+7,79,107,"#070d20",r=7)
    box(x,y+5,79,103,WHITE,r=7)
    box(x,y,79,103,color,r=7)
    line(x+10,y+1,x+10,y+101,"#19234d",3)
    for k in range(6):
        line(x-3,y+12+k*15,x+6,y+12+k*15,ICE,3)
    box(x+21,y+20,46,37,WHITE,r=4)
    txt(x+44,y+39,str(i+1),22,INDIGO,"b","m")


def proportion(t,phase):
    txt(86,174,"UN CAHIER",20,MINT)
    txt(772,174,"250 F CFA",27,WHITE,"b","r")
    starts=[-1,6,6.65,12,12.65,18.7]
    count=0
    for i,start in enumerate(starts):
        q=ease(t,start,start+0.58)
        if q>0:
            notebook(121+i*108,218+97*(1-q),i)
            count+=1
    box(84,362,690,126,"#192746",r=14)
    line(85,425,772,425,"#455473")
    txt(103,394,"Quantité",22,ICE)
    txt(103,457,"Total (F CFA)",22,ICE)
    for k,n in enumerate([1,3,5,6]):
        left=298+119*k
        line(left,363,left,487,"#455473")
        if phase==k:
            box(left+3,365,112,120,"#293870",PURPLE,10)
        txt(left+59,394,str(n),26,WHITE,"b","m")
        price=f"{250*n:,}".replace(","," ") if count>=n and (n<6 or t>20) else "?"
        txt(left+59,457,price,25,GOLD if phase==k else MINT,"b","m")
    labels=[
        ("Prix unitaire", [("Nombre de cahiers","1"), ("Prix total", "1 × 250")], "À payer", "250 F CFA"),
        ("Passer de un à trois", [("Quantité", "1 × 3 = 3"), ("Prix total", "250 × 3")], "À payer", "750 F CFA"),
        ("Vérifier le rapport", [("Pour trois cahiers","750 ÷ 3 = 250"), ("Pour cinq cahiers","1 250 ÷ 5 = 250")], "Coefficient constant", "250 F CFA par cahier"),
        ("Deux méthodes",[("Par doublement", "750 × 2"), ("Par le prix unitaire", "250 × 6")], "À payer", "1 500 F CFA" if t>20 else "?"),
    ]
    sidebar(*labels[phase])


def frame(key,background,t):
    global pen
    im=background.copy()
    pen=ImageDraw.Draw(im)
    phase=min(3,int(t//6))
    {"tir":tir,"tangente":tangente,"proportion":proportion}[key](t,phase)
    box(52,556,74,74,"#6746f6",r=20)
    txt(89,593,f"0{phase+1}",30,WHITE,"b","m")
    a,b=CAPTIONS[key][phase]
    txt(151,570,a,32,WHITE,width=1070)
    txt(151,616,b,27,ICE,"r",width=1070)
    for i in range(phase+1):
        width=282*progress(t+1/FPS,6*i,6*i+6)
        if width>=1:
            box(52+i*297,672,width,6,MINT,r=3)
    return im


def render(key):
    DEST.mkdir(parents=True,exist_ok=True)
    im=base(key)
    title=LABELS[key][2]
    command=["ffmpeg","-hide_banner","-loglevel","error","-y","-f","rawvideo",
             "-pix_fmt","rgb24","-s",f"{W}x{H}","-r",str(FPS),"-i","-","-an",
             "-c:v","libx264","-threads","2","-preset","veryfast","-crf","20",
             "-pix_fmt","yuv420p","-movflags","+faststart","-metadata","title="+title,
             "-metadata","artist=MISSION BEPC & BAC",str(DEST/f"{key}.mp4")]
    with subprocess.Popen(command, stdin=subprocess.PIPE) as proc:
        for i in range(FPS*SECONDS):
            proc.stdin.write(frame(key,im,i/FPS).tobytes())
    if proc.returncode:
        raise RuntimeError(key)


if __name__=="__main__":
    for name in LABELS:
        render(name)
