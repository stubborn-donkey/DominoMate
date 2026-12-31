# 앱 아이콘 만들기: shot.gd가 찍은 그림 + 시작 화면 제목 + 배경 → art/icon/
# 실행: python3 tools/icon/make_icon.py <촬영 폴더> [ko|en|en2]   (Pillow 필요)
import math, os, sys
from PIL import Image, ImageChops, ImageColor, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
# ko 한글 한 줄, en 영어 한 줄, en2 영어 두 줄
SHOT = sys.argv[1]
LANG = sys.argv[2] if len(sys.argv) > 2 else "ko"
INK, DARK, PURPLE, LIGHT = "#1a1020", "#120a1a", "#33245c", "#4a3480"
N = 144 if LANG == "en2" else 176   # 아이콘 한 변의 도트 수 (shot.gd 크기와 같게)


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


def title_ko():   # 게임 시작 화면의 제목 그대로
    t = Image.open(os.path.join(ROOT, "art/title/mate.png")).convert("RGBA").resize((151, 26), 0)
    return t.crop(t.getbbox())


# 영어 제목: 한글 제목과 같은 색·두께의 블록 글자. 글자마다 (폭, 칠할 네모, 뺄 네모)
H = 19
ROUND = [(0, 0, 1, 1), (-1, 0, 1, 1), (0, H-1, 1, 1), (-1, H-1, 1, 1)]
GLYPH = {
    "D": (13, [(0, 0, 13, H)], [(4, 4, 5, H-8), (12, 0, 1, 2), (11, 0, 2, 1), (12, H-2, 1, 2), (11, H-1, 2, 1)]),
    "O": (13, [(0, 0, 13, H)], [(4, 4, 5, H-8)] + ROUND),
    "M": (16, [(0, 0, 4, H), (12, 0, 4, H), (3, 2, 3, 6), (5, 5, 6, 6), (10, 2, 3, 6)], []),
    "I": (8, [(0, 0, 8, H)], []),
    "N": (14, [(0, 0, 4, H), (10, 0, 4, H), (3, 3, 3, 6), (5, 6, 4, 6), (8, 9, 3, 6)], []),
    "A": (13, [(0, 0, 13, H)], [(4, 4, 5, 4), (4, 12, 5, H)] + ROUND[:2]),
    "T": (12, [(0, 0, 12, 4), (4, 0, 4, H)], []),
    "E": (11, [(0, 0, 4, H), (0, 0, 11, 4), (0, 8, 10, 4), (0, H-4, 11, 4)], []),
}

# 두 줄일 때 MATE 폭을 DOMINO(87)에 맞춘 넓은 글자
WIDE = {
    "M": (24, [(0, 0, 6, H), (18, 0, 6, H), (5, 2, 4, 6), (8, 5, 8, 6), (15, 2, 4, 6)], []),
    "A": (20, [(0, 0, 20, H)], [(6, 4, 8, 4), (6, 12, 8, H)] + ROUND[:2]),
    "T": (18, [(0, 0, 18, 4), (6, 0, 6, H)], []),
    "E": (19, [(0, 0, 6, H), (0, 0, 19, 4), (0, 8, 17, 4), (0, H-4, 19, 4)], []),
}


def title_en():
    im = Image.new("RGBA", (200, H + 3))
    x = 0
    lines = []
    for word, face in (("DOMINO", ("#faf0ce", "#faf0ce", "#e5cfa1", "#a3827c", "#6c473e")),
                       ("MATE", ("#fff0a0", "#facb42", "#e2a940", "#ba7124", "#5d3723"))):
        for ch in word:
            w, add, cut = WIDE[ch] if LANG == "en2" and word == "MATE" else GLYPH[ch]
            m = Image.new("1", (w, H))
            d = ImageDraw.Draw(m)
            for on, rects in ((1, add), (0, cut)):
                for rx, ry, rw, rh in rects:
                    rx = rx % w
                    d.rectangle((rx, ry, rx + rw - 1, ry + rh - 1), fill=on)
            on = lambda a, b: 0 <= b < H and m.getpixel((a, b))
            for b in range(H + 3):
                for a in range(w):
                    if on(a, b):
                        c = face[0] if not on(a, b-1) else face[3] if not on(a, b+1) else face[1 if b < 11 else 2]
                    elif any(on(a, b-k) for k in (1, 2, 3)):
                        c = face[4]
                    else:
                        continue
                    im.putpixel((x + a, b), ImageColor.getrgb(c) + (255,))
            if ch == "I":   # 게임 제목의 ㅣ처럼 도미노 한 장
                p = ImageDraw.Draw(im)
                p.rectangle((x + 2, 4, x + 5, 6), fill="#18101d")
                p.rectangle((x + 2, 12, x + 5, 14), fill="#18101d")
                p.line((x, 9, x + 7, 9), fill="#6c473e")
            x += w + 2
        x += 4
        if LANG == "en2":
            lines.append(im.crop(im.getbbox()))
            im = Image.new("RGBA", (200, H + 3))
            x = 0
    if lines:   # 두 줄로 쌓기
        im = Image.new("RGBA", (200, 2*H + 8))
        im.alpha_composite(lines[0], (0, 0))
        im.alpha_composite(lines[1], (0, H + 4))
    return im.crop(im.getbbox())


def front(with_title=True):   # 투명 바탕의 도미노 + 제목
    im = Image.new("RGBA", (N, N))
    flat = lambda c: Image.new("RGBA", (N, N), c)
    s = hard(Image.open(os.path.join(SHOT, "fire.png")).convert("RGBA"))
    s.alpha_composite(hard(Image.open(os.path.join(SHOT, "body.png")).convert("RGBA")))
    x0, y0, x1, y1 = s.getchannel("A").getbbox()
    cy = (56 if LANG == "en2" else 76) if with_title else N/2
    s = ImageChops.offset(s, round(N/2 - (x0+x1)/2), round(cy - (y0+y1)/2))
    edge = grow(s.getchannel("A"), 2)
    im.paste(flat((10, 4, 20, 110)), (0, 0), ImageChops.offset(edge, 0, 4))
    im.paste(flat(INK), (0, 0), edge)
    im.alpha_composite(s)
    if with_title:   # 제목 밑으로 삐져나온 도미노 끝과 그림자는 지운다
        im.paste((0, 0, 0, 0), (0, N - 46, N, N))
    if with_title:
        t = title_en() if LANG != "ko" else title_ko()
        x, y = (N - t.width)//2, {"ko": 117, "en": 119, "en2": 87}[LANG]
        q = Image.new("RGBA", (N, N))
        q.alpha_composite(t, (x, y))
        a = q.getchannel("A").point(lambda v: 255 if v > 99 else 0)
        ImageDraw.Draw(a).rectangle((x + 6, y + (7 if LANG == "ko" else 2), x + t.width - 6, y + t.height - 3), fill=255)
        a = grow(a, 2)
        im.paste(flat(DARK), (0, 2), a)
        im.paste(flat(DARK), (0, 0), a)
        im.alpha_composite(q)
    return im


def save(im, size, name, mode="RGB"):
    k = max(1, math.ceil(size / im.width) + 1) if mode == "RGB" else size // math.gcd(size, im.width)
    big = im.resize((im.width*k, im.height*k), 0)
    big.resize((size, size), Image.LANCZOS if mode == "RGB" else Image.BOX).convert(mode).save(os.path.join(ROOT, "art/icon", name), optimize=True)


full = back(N)
full.alpha_composite(front())
for size, name in ((1024, "icon.png"), (512, "icon_512.png"), (192, "icon_192.png"), (180, "icon_180.png"), (192, "android/main_192.png")):
    save(full, size, name)
tiny = back(N)   # 아주 작은 크기는 제목을 뺀다
tiny.alpha_composite(front(False))
save(tiny, 32, "icon_32.png")
# 안드로이드 적응형: 432 중 가운데 동그라미(지름 288)만 보일 수 있어, 제목 끝까지 그 안에 들어가게 줄인다.
W = 240 if LANG == "en2" else 288
wide = Image.new("RGBA", (W, W))
wide.alpha_composite(front(), ((W - N)//2, (W - N)//2 + (0 if LANG == "en2" else 2)))
save(wide, 432, "android/adaptive_fore_432.png", "RGBA")
save(back(W), 432, "android/adaptive_back_432.png")
