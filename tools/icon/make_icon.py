# 앱 아이콘 만들기: shot.gd가 찍은 그림 + 시작 화면 제목 + 배경 → art/icon/
# 실행: python3 tools/icon/make_icon.py <촬영 폴더>   (Pillow 필요)
import math, os, sys
from PIL import Image, ImageChops, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
SHOT = sys.argv[1]
INK, DARK, PURPLE, LIGHT = "#1a1020", "#120a1a", "#33245c", "#4a3480"
N = 176   # 아이콘 한 변의 도트 수


def hard(im):
    im.putalpha(im.getchannel("A").point(lambda v: 255 if v > 110 else 0))
    return im


def grow(a, r):
    for _ in range(r):
        q = a
        for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            q = ImageChops.lighter(q, ImageChops.offset(a, *d))
        a = q
    return a


def back(n):   # 가운데에서 퍼지는 두 색 빛줄기
    im = Image.new("RGBA", (n, n), PURPLE)
    d = ImageDraw.Draw(im)
    for k in range(12):
        a = k * math.tau / 12 + .13
        pts = [(n/2 + n*1.2*math.cos(t), n/2 + n*1.2*math.sin(t)) for t in (a, a + math.tau/24)]
        d.polygon([(n/2, n/2)] + pts, fill=LIGHT)
    return im


def front(with_title=True):   # 투명 바탕의 도미노 + 제목
    im = Image.new("RGBA", (N, N))
    flat = lambda c: Image.new("RGBA", (N, N), c)
    s = hard(Image.open(os.path.join(SHOT, "fire.png")).convert("RGBA"))
    s.alpha_composite(hard(Image.open(os.path.join(SHOT, "body.png")).convert("RGBA")))
    x0, y0, x1, y1 = s.getchannel("A").getbbox()
    cy = 76 if with_title else 88
    s = ImageChops.offset(s, round(88 - (x0+x1)/2), round(cy - (y0+y1)/2))
    edge = grow(s.getchannel("A"), 2)
    im.paste(flat((10, 4, 20, 110)), (0, 0), ImageChops.offset(edge, 0, 4))
    im.paste(flat(INK), (0, 0), edge)
    im.alpha_composite(s)
    if with_title:   # 제목 밑으로 삐져나온 도미노 끝과 그림자는 지운다
        im.paste((0, 0, 0, 0), (0, 130, N, N))
    if with_title:
        t = Image.open(os.path.join(ROOT, "art/title/mate.png")).convert("RGBA").resize((151, 26), 0)
        t = t.crop(t.getbbox())
        x, y = (N - t.width)//2, 117
        q = Image.new("RGBA", (N, N))
        q.alpha_composite(t, (x, y))
        a = q.getchannel("A").point(lambda v: 255 if v > 99 else 0)
        ImageDraw.Draw(a).rectangle((x + 6, y + 7, x + t.width - 6, y + t.height - 3), fill=255)
        a = grow(a, 2)
        im.paste(flat(DARK), (0, 2), a)
        im.paste(flat(DARK), (0, 0), a)
        im.alpha_composite(q)
    return im


def save(im, size, name, mode="RGB"):
    k = max(1, math.ceil(size / im.width) + 1)
    big = im.resize((im.width*k, im.height*k), 0)
    big.resize((size, size), Image.LANCZOS if mode == "RGB" else Image.BOX).convert(mode).save(os.path.join(ROOT, "art/icon", name), optimize=True)


full = back(N)
full.alpha_composite(front())
for size, name in ((1024, "icon.png"), (512, "icon_512.png"), (192, "icon_192.png"), (180, "icon_180.png"), (192, "android/main_192.png")):
    save(full, size, name)
tiny = back(N)   # 아주 작은 크기는 제목을 뺀다
tiny.alpha_composite(front(False))
save(tiny, 32, "icon_32.png")
# 안드로이드 적응형: 432 중 가운데 288만 보임. 한 도트 = 1.5점으로 그려 제목 끝까지 동그라미 안에 넣는다.
wide = Image.new("RGBA", (288, 288))
wide.alpha_composite(front(), (56, 58))
save(wide, 432, "android/adaptive_fore_432.png", "RGBA")
save(back(288), 432, "android/adaptive_back_432.png")
