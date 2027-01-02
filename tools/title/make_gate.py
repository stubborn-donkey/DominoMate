# 게임 시작 전환에 내려오는 왕궁 성문 그림 만들기
#   python3 tools/title/make_gate.py   (Pillow 필요, 미노킹 모습은 gate_king.gd 로 먼저 찍음)
# 결과: art/title/gate.png      문짝(창살 사이는 투명, 가운데 기준, 넓은 폰·태블릿까지 덮는 720x480)
#       art/title/gate_rail.png 아래 가로대 + 바닥에 박히는 쇠창살 끝
# 전부 쇠 한 가지. 색은 시작 화면의 폐허(보랏빛 회색)에서 가져옴
import math, os, random
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../art/title")
W, H = 720, 480
CX, CY = W // 2, H // 2
INK = (11, 8, 15)
IRON = [(27, 22, 31), (38, 31, 42), (50, 42, 54), (65, 55, 68), (88, 77, 90), (122, 110, 124)]
rnd = random.Random(7)

im = Image.new("RGBA", (W, H), (0, 0, 0, 0))               # 창살 사이는 뚫려 있음
d = ImageDraw.Draw(im)
px = im.load()
box = lambda x, y, w, h, c, dr=None: (dr or d).rectangle([x, y, x + w - 1, y + h - 1], fill=c)

def rivet(x, y, pal=IRON, dr=None):
    box(x - 1, y - 1, 6, 6, INK, dr)
    box(x, y, 4, 4, pal[3], dr)
    box(x, y, 3, 2, pal[-1], dr)
    box(x + 1, y + 3, 3, 1, pal[1], dr)

# 1) 세로 창살: 24점마다 하나, 둥근 쇠막대처럼 왼쪽이 밝고 오른쪽이 어두움
PW, GAP = 48, 24
bars = [CX + GAP // 2 + GAP * k for k in range(-15, 15)]
for x in bars:
    box(x - 7, 0, 14, H, INK)
    for w0, w, c in ((-5, 10, 2), (-5, 1, 3), (-4, 2, 5), (-2, 2, 4), (0, 2, 3), (4, 1, 1)):
        box(x + w0, 0, w, H, IRON[c])
    for _ in range(7):                                  # 두드린 자국과 녹
        y = rnd.randrange(H)
        box(x + rnd.choice((-3, 0, 2)), y, 2, rnd.randrange(2, 7), rnd.choice((IRON[1], IRON[3])))

# 2) 가로 쇠띠: 창살과 만나는 곳마다 못
ROWS = (CY - 228, CY - 156, CY - 84, CY + 60, CY + 132, CY + 204)
for y in ROWS:
    box(0, y - 2, W, 20, INK)
    box(0, y, W, 16, IRON[3]); box(0, y, W, 2, IRON[5]); box(0, y + 2, W, 2, IRON[4]); box(0, y + 12, W, 4, IRON[1])
    for x in bars:
        rivet(x - 2, y + 6)
# 3) 가운데 무늬의 테: 창살을 묶은 둥근 쇠고리. 안쪽은 막지 않아서 창살이 그대로 보임
R = 82
for y in range(CY - R - 3, CY + R + 7):
    for x in range(CX - R - 3, CX + R + 4):
        ax, ay = (x - CX) // 2 * 2 + 1, (y - CY) // 2 * 2 + 1   # 2점 단위 계단으로 도트 느낌
        r = math.hypot(ax, ay)
        if R - 12 <= r < R + 3 or R - 10 <= math.hypot(ax, ay - 4) < R + 3: px[x, y] = INK + (255,)
        if R - 10 <= r < R:
            lit = -(ax + ay) / r / 1.414                        # 1 = 왼쪽 위(밝음), -1 = 오른쪽 아래
            outer = r >= R - 3
            inner = r < R - 7
            v = 3 + (lit if outer else -lit if inner else 0) * 2
            px[x, y] = IRON[max(1, min(5, round(v)))] + (255,)
for k in range(12):                                     # 테 위의 못
    a = math.tau * (k + .5) / 12
    rivet(round(CX + math.cos(a) * (R - 5)) - 2, round(CY + math.sin(a) * (R - 5)) - 2)

# 4) 미노킹: gate_king.gd 로 찍은 모형을 쇠로 부어 만든 부조처럼 바꿈. 색은 버리고 면마다 쇠 밝기만 남김
src = Image.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "gate_king.png")).convert("RGBA")
src = src.crop(src.getbbox())
kw, kh = src.size
sp = src.load()
def tone(x, y):
    """그 자리의 쇠 밝기 단계. None = 왕 바깥, -1 = 파낸 홈"""
    if not (0 <= x < kw and 0 <= y < kh) or sp[x, y][3] < 128: return None
    r, g, b, _ = sp[x, y]
    l = r * .3 + g * .59 + b * .11
    if b > r + 20:                                      # 파란 곳: 몸통의 보석과 줄은 홈, 망토는 주름
        if abs(x - kw / 2) < 27 : return -1
        return 1 if l < 75 else 2 if l < 118 else 3
    if l > 215: return 4 if (x - kw / 2) + (y // 2 * 2 - kh * .55) * .5 < -2 else 3                                # 도미노 몸(크림색)
    if l > 165: return 5 if y < kh * .36 else 4                                # 금테
    return 2                                            # 구릿빛 그늘
kx, ky = CX - kw // 2, CY - kh // 2 - 2
t = [[tone(x, y) for x in range(kw)] for y in range(kh)]
get = lambda x, y: t[y][x] if 0 <= x < kw and 0 <= y < kh else None
for y in range(CY + 56, CY + R - 11):                   # 왕의 발밑: 가로띠 조각이 어수선해서 그늘로 덮음
    for x in range(CX - 44, CX + 44):
        if math.hypot(x - CX, y - CY) < R - 10: px[x, y] = INK + (255,)
for y in range(-3, kh + 5):                             # 검은 외곽선과 아래 그림자
    for x in range(-3, kw + 4):
        if get(x, y) is None and any(get(x + i, y + j) is not None for i, j in
                ((1, 0), (-1, 0), (2, 0), (-2, 0), (0, 1), (0, -1), (0, 2), (0, -2), (0, -3), (0, -4), (1, 1), (-1, 1), (1, -1), (-1, -1))):
            px[kx + x, ky + y] = INK + (255,)
for y in range(kh):
    for x in range(kw):
        v = t[y][x]
        if v is None: continue
        if v < 0: c = INK
        else:                                           # 왼쪽·위 모서리는 빛, 오른쪽·아래 모서리는 그늘
            if get(x - 1, y) is None or get(x, y - 1) is None: v += 2
            elif get(x + 1, y) is None or get(x, y + 1) is None: v -= 1
            elif get(x - 1, y) == -1 or get(x, y - 1) == -1: v += 2
            c = IRON[max(1, min(5, v))]
        px[kx + x, ky + y] = c + (255,)

im.save(os.path.join(OUT, "gate.png"), optimize=True)

# 5) 아래 가로대(30점) + 쇠창살 끝(22점). 문이 닫히면 창살은 화면 아래로 사라짐
rail = Image.new("RGBA", (W, 52), (0, 0, 0, 0))
r = ImageDraw.Draw(rail)
for x in range(CX - PW * 7 - PW // 2, W, PW // 2):
    c = x + PW // 4
    for k in range(20):
        w = 7 if k < 6 else max(0, 7 - (k - 4) // 2)
        box(c - w - 2, 30 + k, w * 2 + 4, 3, INK, r)
    for k in range(18):
        w = 7 if k < 6 else max(0, 7 - (k - 4) // 2)
        box(c - w, 30 + k, w * 2, 1, IRON[2], r)
        box(c - w, 30 + k, max(1, w // 2), 1, IRON[5], r)
        box(c + w - max(1, w // 2), 30 + k, max(1, w // 2), 1, IRON[1], r)
box(0, 0, W, 32, INK, r)
box(0, 2, W, 2, IRON[4], r); box(0, 4, W, 2, IRON[1], r)
box(0, 7, W, 21, IRON[3], r); box(0, 7, W, 2, IRON[5], r); box(0, 9, W, 2, IRON[4], r)
box(0, 24, W, 4, IRON[1], r)
for x in range(CX - PW * 7 - PW // 2, W, PW):
    rivet(x - 2, 15, dr=r)
    m = x + PW // 2                                     # 못 사이 마름모 쇠장식
    for k in range(-5, 6):
        w = 6 - abs(k)
        box(m - w - 1, 17 + k, w * 2 + 2, 1, INK, r)
    for k in range(-4, 5):
        w = 5 - abs(k)
        box(m - w, 17 + k, w * 2, 1, IRON[4] if k < 0 else IRON[2], r)
    box(m - 2, 15, 2, 2, IRON[5], r)
rail.save(os.path.join(OUT, "gate_rail.png"), optimize=True)
