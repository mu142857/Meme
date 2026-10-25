"""校园伪人 Toy 封面：4:3（1200×900）和 1:1（500×500），输出到 校园伪人/宣传素材/。
照着前作 meme/美术/_工具/封面.py 的版式（大像素字标题、人脸识别框、「伪人」红印、底部监控读数窗），
但配色换成校园色，免得被当成同一个游戏：
- 背景是游戏里 CAM-01 校门口的监控画面，压成偏冷的蓝灰（前作是整片夜视绿）；
- 标题白字配校服藏青阴影，旁边小字「2026」（和前作同一个位置，但用浅蓝），「寻找伪人」是白字压在一块印章红上（前作是黄字）；
- 识别框、读数窗用校服的浅蓝和藏青，感叹号、印章、横幅用红；
- 前作的黄黑警戒带换成：上面一条红横幅「热烈欢迎同学们返校」，下面一截校门的伸缩门。
吉祥物是嘉豪：默认用原梗照片（作者：这是梗，允许二创，随便放），抠图在 宣传素材/素材/；
另出一版 _备选_游戏画版，用游戏里 Codex 画的 jiahao_03，照片版万一过不了审就换这张。
底部读数：作者定了两张都用「未识别到人脸！」。
用法：python3 封面.py"""
import os, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageEnhance

HERE = os.path.dirname(os.path.abspath(__file__))
CAMPUS = os.path.normpath(os.path.join(HERE, '../../campus'))
ART = os.path.normpath(os.path.join(HERE, '../生成图'))
OUT = os.path.normpath(os.path.join(HERE, '../../宣传素材')); os.makedirs(OUT, exist_ok=True)
FONT = CAMPUS + '/Shared/PixelFont.ttf'

WHITE = (244, 244, 238); NAVY = (24, 34, 78); BLUE = (52, 92, 176); PALE = (186, 216, 255)
RED = (200, 40, 46); LCD_TXT = (206, 226, 255); ALERT = (240, 84, 84)

# 两张嘉豪：图、脸的位置（原图坐标：额头/眼睛到口罩底）、脸中心、胸口（盖印章的地方）
PERSONS = {
	'photo': dict(path=OUT + '/素材/嘉豪_梗照片_抠图.png', face=(215, 165, 410, 350), face_c=(312, 258), chest=(335, 450), contrast=1.35, eyes=(232, 188, 400, 245)),
	'art': dict(path=ART + '/jiahao_03.png', face=(360, 470, 700, 790), face_c=(530, 630), chest=(560, 960)),
}


def font(px): return ImageFont.truetype(FONT, px)


def text(d, xy, s, px, fill, shadow=None):
	f = font(px)
	if shadow:
		for dx, dy in shadow[1]:
			d.text((xy[0] + dx, xy[1] + dy), s, font=f, fill=shadow[0])
	d.text(xy, s, font=f, fill=fill)


def cctv(size, focus_x=0.5):
	"""校门口的监控画面铺满，压成偏冷的蓝灰。"""
	bg = Image.open(CAMPUS + '/Art/feed/feed_corridor_A.png').convert('RGB')
	bg = blank_sign(bg)
	W, H = size; s = max(W / bg.width, H / bg.height)
	bg = bg.resize((round(bg.width * s), round(bg.height * s)), Image.LANCZOS)
	x0 = int((bg.width - W) * focus_x); y0 = int((bg.height - H) * 0.35)
	bg = bg.crop((x0, y0, x0 + W, y0 + H))
	r, g, b = bg.split()
	r = r.point(lambda v: int(v * 0.82)); g = g.point(lambda v: int(v * 0.92)); b = b.point(lambda v: min(255, int(v * 1.04 + 18)))
	return Image.merge('RGB', (r, g, b)).convert('RGBA')


def blank_sign(bg):
	"""校门横梁上的校名牌（484×424 图上 x 152～332、y 40～78）：金字抹掉，只留一块深红牌子
	（作者：「木城一中」识别度太低，封面上不出现校名）。"""
	x0, y0, x1, y1 = 160, 47, 325, 72
	px_ = bg.load(); reds = []
	for y in range(41, 78):
		for x in range(153, 332):
			if not (x0 <= x <= x1 and y0 <= y <= y1): reds.append(px_[x, y])
	reds = [c for c in reds if c[0] > 90 and c[0] > c[1] * 1.8]
	red = tuple(sum(c[i] for c in reds) // len(reds) for i in range(3))
	random.seed(5)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			n = random.randint(-8, 8)
			px_[x, y] = tuple(max(0, min(255, v + n)) for v in red)
	return bg


def vignette(im, strength=0.5):
	W, H = im.size; m = Image.new('L', (W, H), 0); d = ImageDraw.Draw(m)
	d.ellipse((-W * 0.25, -H * 0.2, W * 1.25, H * 1.2), fill=255); m = m.filter(ImageFilter.GaussianBlur(W * 0.12))
	dark = Image.new('RGBA', (W, H), (6, 10, 26, 255))
	return Image.composite(im, Image.blend(im, dark, strength), m)


def scanlines(im, every, alpha=34):
	W, H = im.size; ov = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(ov)
	for y in range(0, H, every): d.line([(0, y), (W, y)], fill=(0, 0, 0, alpha))
	return Image.alpha_composite(im, ov)


def jiahao(P, scale):
	im = Image.open(P['path']).convert('RGBA')
	if P.get('contrast'):                                     # 照片原来灰蒙蒙的，提对比，眼睛那一条再单独提亮
		a = im.getchannel('A'); rgb = ImageEnhance.Contrast(im.convert('RGB')).enhance(P['contrast'])
		if P.get('eyes'):
			ex0, ey0, ex1, ey1 = P['eyes']
			m = Image.new('L', im.size, 0); ImageDraw.Draw(m).ellipse((ex0, ey0, ex1, ey1), fill=255)
			m = m.filter(ImageFilter.GaussianBlur((ey1 - ey0) * 0.35))
			lit = ImageEnhance.Contrast(ImageEnhance.Brightness(rgb).enhance(1.35)).enhance(1.15)
			rgb = Image.composite(lit, rgb, m)
		im = rgb.convert('RGBA'); im.putalpha(a)
	im = im.resize((round(im.width * scale), round(im.height * scale)), Image.LANCZOS)
	if P.get('contrast'):                                     # 放大后发软，锐化一下
		a = im.getchannel('A'); im = im.convert('RGB').filter(ImageFilter.UnsharpMask(radius=2 * scale, percent=90, threshold=2)).convert('RGBA'); im.putalpha(a)
	return im


def sticker(person, W, H, at, k):
	"""照片版：贴纸那种白色粗描边，外面一圈红光，让嘉豪从背景里跳出来（作者：嘉豪不突出，像普通人脸）。
	返回（描边层, 他身后压暗用的遮罩）。"""
	a = Image.new('L', (W, H), 0); a.paste(person.getchannel('A'), at)
	a = a.point(lambda v: 255 if v > 100 else 0)
	edge = a.filter(ImageFilter.MaxFilter(8 * k + 1)).filter(ImageFilter.GaussianBlur(0.6 * k))
	glow = a.filter(ImageFilter.MaxFilter(12 * k + 1)).filter(ImageFilter.GaussianBlur(9 * k))
	ov = Image.new('RGBA', (W, H), (226, 40, 52, 0)); ov.putalpha(glow.point(lambda v: min(255, v * 300 // 255)))
	line = Image.new('RGBA', (W, H), (248, 250, 255, 0)); line.putalpha(edge)
	shade = a.filter(ImageFilter.MaxFilter(30 * k + 1)).filter(ImageFilter.GaussianBlur(40 * k))
	return Image.alpha_composite(ov, line), shade


def rim(person, W, H, at, k):
	"""嘉豪的黑衣服压在夜里会糊进背景：身后描一圈浅蓝的「被锁定」轮廓，再透一点光。"""
	a = Image.new('L', (W, H), 0); a.paste(person.getchannel('A'), at)
	a = a.point(lambda v: 255 if v > 90 else 0)
	edge = a.filter(ImageFilter.MaxFilter(2 * k + 1 | 1))
	glow = a.filter(ImageFilter.MaxFilter(6 * k + 1 | 1)).filter(ImageFilter.GaussianBlur(6 * k))
	ov = Image.new('RGBA', (W, H), PALE + (0,))
	ov.putalpha(glow.point(lambda v: v * 110 // 255))
	line = Image.new('RGBA', (W, H), PALE + (0,)); line.putalpha(edge.point(lambda v: v * 230 // 255))
	return Image.alpha_composite(ov, line)


def sorted_box(a, b, c, e): return (min(a, c), min(b, e), max(a, c), max(b, e))


def face_box(d, box, k):
	"""人脸识别框：四个角的粗括号、中间十字、框里稀疏网点（和前作同一套，换成浅蓝）。"""
	x0, y0, x1, y1 = box; L = (x1 - x0) // 4
	for (cx, cy, sx, sy) in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x0, y1, 1, -1), (x1, y1, -1, -1)):
		d.rectangle(sorted_box(cx, cy, cx + sx * L, cy + sy * k), fill=PALE + (255,))
		d.rectangle(sorted_box(cx, cy, cx + sx * k, cy + sy * L), fill=PALE + (255,))
	mx, my = (x0 + x1) // 2, (y0 + y1) // 2
	for g in range(x0 + 2 * k, x1 - k, 3 * k):
		for h in range(y0 + 2 * k, y1 - k, 3 * k):
			d.rectangle((g, h, g, h), fill=PALE + (70,))
	d.rectangle((mx - 3 * k, my, mx + 3 * k, my), fill=PALE + (200,)); d.rectangle((mx, my - 3 * k, mx, my + 3 * k), fill=PALE + (200,))


def scan_band(W, H, y, x0, x1, scale, tail=None):
	ov = Image.new('RGBA', (W, H), (0, 0, 0, 0)); d = ImageDraw.Draw(ov)
	tail = tail or int(60 * scale)
	for i in range(tail):
		d.line([(x0, y - i), (x1, y - i)], fill=(150, 200, 255, int(80 * (1 - i / tail) ** 2)))
	d.rectangle((x0, y - scale, x1, y + scale), fill=(220, 236, 255, 235))
	return ov.filter(ImageFilter.GaussianBlur(0.6 * scale))


def stamp(word, px):
	"""红色印章：实心红底、字镂空白，边上掉色（同前作）。"""
	pad = max(3, px // 6); f = font(px)
	bb = ImageDraw.Draw(Image.new('RGBA', (1, 1))).textbbox((0, 0), word, font=f)
	Wd, Hd = bb[2] - bb[0] + pad * 2, px + pad * 2
	im = Image.new('RGBA', (Wd, Hd), RED + (255,)); d = ImageDraw.Draw(im); d.fontmode = '1'
	d.text(((Wd - (bb[2] - bb[0])) // 2 - bb[0], (Hd - (bb[3] - bb[1])) // 2 - bb[1]), word, font=f, fill=(250, 238, 230, 255))
	random.seed(7); p_ = im.load()
	for y in range(Hd):
		for x in range(Wd):
			edge = min(x, y, Wd - 1 - x, Hd - 1 - y)
			if (edge < 2 and random.random() < 0.3) or random.random() < 0.015:
				p_[x, y] = (0, 0, 0, 0)
	return im


def banner(bw, bh, words, px):
	"""一条红横幅（小画布像素）：红布、上下两道暗边、白字；两头系绳。"""
	im = Image.new('RGBA', (bw, bh), (0, 0, 0, 0)); d = ImageDraw.Draw(im); d.fontmode = '1'
	d.rectangle((0, 0, bw - 1, bh - 1), fill=(186, 34, 40, 255))
	d.rectangle((0, 0, bw - 1, 0), fill=(222, 70, 66, 255)); d.rectangle((0, bh - 1, bw - 1, bh - 1), fill=(120, 20, 30, 255))
	for x in range(0, bw, 9):                                   # 布上的褶子
		d.rectangle((x, 2, x, bh - 3), fill=(172, 30, 38, 255))
	tw = int(d.textlength(words, font=font(px)))
	gap = 60
	x = (bw - tw) // 2
	while x - tw - gap > -tw: x -= tw + gap
	while x < bw:
		d.text((x, (bh - px) // 2), words, font=font(px), fill=(250, 240, 226, 255))
		x += tw + gap
	return im


def gate(d, y0, w, gh):
	"""一截伸缩门：上下两根轨道，竖杆之间交叉的斜条（钢灰），底下几个小轮子。"""
	STEEL = (160, 170, 186, 255); HI = (214, 222, 234, 255); DK = (64, 72, 92, 255)
	d.rectangle((0, y0, w, y0 + gh), fill=(26, 32, 54, 255))     # 门后面是夜里的地面
	d.rectangle((0, y0, w, y0 + 2), fill=HI); d.rectangle((0, y0 + 3, w, y0 + 3), fill=DK)
	d.rectangle((0, y0 + gh - 4, w, y0 + gh - 2), fill=STEEL); d.rectangle((0, y0 + gh - 1, w, y0 + gh - 1), fill=DK)
	step = 14; top, bot = y0 + 4, y0 + gh - 5
	for x in range(-step, w + step, step):
		d.line([(x, top), (x + step, bot)], fill=STEEL, width=2)
		d.line([(x + step, top), (x, bot)], fill=STEEL, width=2)
		d.rectangle((x, top, x + 1, bot), fill=HI)
	for x in range(6, w, step * 3):
		d.rectangle((x, y0 + gh - 2, x + 3, y0 + gh), fill=DK)


def readout(d, w, h, L, words):
	"""底下一整条：白色外壳（校服的白）上沿一道蓝杠，嵌着藏青的液晶读数窗，浅蓝字，红感叹号。"""
	bh = L['bar_h']; top = h - bh
	d.rectangle((0, top, w, h), fill=(206, 212, 224, 255))
	d.rectangle((0, top, w, top + 2), fill=BLUE + (255,))        # 校服袖子上那道蓝杠
	d.rectangle((0, top + 3, w, top + 3), fill=(232, 236, 244, 255))
	random.seed(3)
	for _ in range(w * bh // 14):
		x, y = random.randrange(w), random.randrange(top + 4, h)
		v = random.choice([190, 198, 216])
		d.point((x, y), fill=(v, v + 4, v + 14, 255))
	m = L['bar_pad']; wx0, wy0, wx1, wy1 = m, top + 4 + m, w - m - 1, top + 4 + m + L['lcd_h']
	d.rectangle((wx0 - 2, wy0 - 2, wx1 + 2, wy1 + 2), fill=(40, 46, 70, 255))
	d.rectangle((wx0 - 2, wy1 + 1, wx1 + 2, wy1 + 2), fill=(150, 156, 176, 255))
	d.rectangle((wx0, wy0, wx1, wy1), fill=(20, 30, 62, 255))
	d.rectangle((wx0, wy0, wx1, (wy0 + wy1) // 2), fill=(26, 38, 76, 255))
	tx_, ty_ = wx0 + L['lcd_px'] // 2, wy0 + (wy1 - wy0 + 1 - L['lcd_px']) // 2 - 1
	body, bang = (words[:-1], words[-1]) if words.endswith('！') else (words, '')
	text(d, (tx_, ty_), body, L['lcd_px'], LCD_TXT + (255,))
	if bang:
		text(d, (tx_ + int(d.textlength(body, font=font(L['lcd_px']))), ty_), bang, L['lcd_px'], ALERT + (255,))
	ly = wy1 + 5
	for i, c in enumerate([BLUE, (250, 250, 250), RED]):
		d.rectangle((wx0 + 4 + i * 10, ly, wx0 + 10 + i * 10, ly + 1), fill=c + (255,))


def make(W, H, k, L, words, who='photo'):
	w, h = W // k, H // k
	im = cctv((W, H), L['bg_x'])
	# 嘉豪（高清）
	P = PERSONS[who]; L = dict(L, **L.get(who, {})); FACE, FACE_C, CHEST = P['face'], P['face_c'], P['chest']
	s = L['jh_s']; jh = jiahao(P, s)
	jx = int(W * L['face'][0] - FACE_C[0] * s); jy = int(H * L['face'][1] - FACE_C[1] * s)
	box = tuple(int(v) for v in (jx + FACE[0] * s, jy + FACE[1] * s, jx + FACE[2] * s, jy + FACE[3] * s))
	if who == 'photo':
		# 背景先虚化、在他身后压暗，打完扫描线和暗角，再贴描边和人（人不进暗角，只叠一层淡扫描线）
		line, shade = sticker(jh, W, H, (jx, jy), k)
		im = im.filter(ImageFilter.GaussianBlur(1.5 * k))
		im = Image.composite(Image.blend(im, Image.new('RGBA', (W, H), (6, 10, 26, 255)), 0.5), im, shade)
		im = scanlines(im, k)
		im = vignette(im, 0.45)
		im = Image.alpha_composite(im, line)
		pl = Image.new('RGBA', (W, H), (0, 0, 0, 0)); pl.alpha_composite(jh, (jx, jy))
		im = Image.alpha_composite(im, pl)
		ov = Image.new('RGBA', (W, H), (0, 0, 0, 0)); dd = ImageDraw.Draw(ov)
		for y in range(0, H, k): dd.line([(0, y), (W, y)], fill=(0, 0, 0, 18))
		ov.putalpha(Image.composite(ov.getchannel('A'), Image.new('L', (W, H), 0), pl.getchannel('A')))
		im = Image.alpha_composite(im, ov)
		bh_ = box[3] - box[1]                                 # 眼睛是梗的一半：光带扫在口罩下沿，拖尾不盖到眼睛
		im = Image.alpha_composite(im, scan_band(W, H, box[1] + int(bh_ * 0.96), box[0], box[2], k, int(bh_ * 0.4)))
	else:
		im = Image.alpha_composite(im, rim(jh, W, H, (jx, jy), k))
		im.alpha_composite(jh, (jx, jy))
		im = Image.alpha_composite(im, scan_band(W, H, box[1] + int((box[3] - box[1]) * 0.62), box[0], box[2], k))
		im = scanlines(im, k)
		im = vignette(im, 0.45)
	# 像素层
	px = Image.new('RGBA', (w, h), (0, 0, 0, 0)); d = ImageDraw.Draw(px); d.fontmode = '1'
	face_box(d, tuple(v // k for v in box), 2)
	if L.get('label'):                                        # 识别框左上角的小标签：不认识这个梗的人也知道这是个角色
		lp = L['label']; bx0, by0 = box[0] // k, box[1] // k
		lw = int(d.textlength('目标：嘉豪', font=font(lp)))
		d.rectangle((bx0, by0 - lp - 6, bx0 + lw + 7, by0 - 3), fill=RED + (255,))
		d.rectangle((bx0, by0 - lp - 6, bx0 + lw + 7, by0 - lp - 6), fill=(236, 90, 84, 255))
		text(d, (bx0 + 4, by0 - lp - 4), '目标：嘉豪', lp, WHITE + (255,))
	big_sh = (NAVY + (255,), [(2, 2), (3, 3), (4, 4)]); sm_sh = (NAVY + (255,), [(1, 1), (2, 2)])
	tx, ty = L['title']
	if L.get('tag_inline'):                                   # 「2026」放在「校园」右边（作者：不出现校名）
		y = ty
		tag_x = tx + int(d.textlength(L['lines'][0], font=font(L['t_big']))) + 8
		tag_y = ty + L['t_big'] - L['t_small'] - 4
	else:
		tag_x, tag_y = tx + 2, ty
		y = ty + L['t_small'] + 4
	text(d, (tag_x, tag_y), '2026', L['t_small'], PALE + (255,), sm_sh)
	for line in L['lines']:
		text(d, (tx, y), line, L['t_big'], WHITE + (255,), big_sh)
		y += L['t_big'] + 2
	# 「寻找伪人」：白字压在一块印章红上
	sp = L['sub_px']; sy = y + L['sub_gap']; pad = L['sub_pad']
	sw = int(d.textlength('寻找伪人', font=font(sp)))
	d.rectangle((tx + 2 + 3, sy - pad + 3, tx + 2 + sw + pad * 2 + 3, sy + sp + pad + 3), fill=NAVY + (255,))
	d.rectangle((tx + 2, sy - pad, tx + 2 + sw + pad * 2, sy + sp + pad), fill=RED + (255,))
	d.rectangle((tx + 2, sy - pad, tx + 2 + sw + pad * 2, sy - pad), fill=(232, 78, 74, 255))
	text(d, (tx + 2 + pad, sy), '寻找伪人', sp, WHITE + (255,))
	if L.get('cam'):
		cx_, cy_ = L['cam']
		d.rectangle((cx_, cy_ + 3, cx_ + 7, cy_ + 10), fill=ALERT + (255,))
		text(d, (cx_ + 12, cy_), 'CAM-01 校门口', 14, PALE + (255,), sm_sh)
	readout(d, w, h, L, words)
	if L.get('cam_low'):                                      # 识别框上面让给标签，机位字挪到外壳上、小灯右边
		text(d, (w - 6 - int(d.textlength('CAM-01 校门口', font=font(14))), h - L['bar_h'] + 4 + L['bar_pad'] + L['lcd_h'] + 3), 'CAM-01 校门口', 14, (70, 80, 110, 255))
	if L.get('gate'): gate(d, h - L['gate'], w, L['gate'])
	im = Image.alpha_composite(im, px.resize((W, H), Image.NEAREST))
	if L.get('banner'):                                       # 红横幅（贴在动态页会裁掉的上面那条里），先按像素画再微微转
		by, bh_, ang = L['banner']
		b = banner(w + 60, bh_, '热烈欢迎同学们返校', 14)
		b = b.resize((b.width * k, b.height * k), Image.NEAREST).rotate(ang, resample=Image.BICUBIC, expand=True)
		sh_ = Image.new('RGBA', b.size, (0, 0, 0, 0)); sh_.putalpha(b.getchannel('A').point(lambda v: v * 110 // 255))
		im.alpha_composite(sh_.filter(ImageFilter.GaussianBlur(2 * k)), ((W - b.width) // 2 + k, by * k - b.height // 2 + 3 * k))
		im.alpha_composite(b, ((W - b.width) // 2, by * k - b.height // 2))
	# 「伪人」红印盖在嘉豪胸口
	st = stamp('伪人', L['stamp_px'])
	st = st.resize((st.width * k, st.height * k), Image.NEAREST).rotate(-12, resample=Image.BICUBIC, expand=True)
	if L.get('stamp_at'): cx, cy = int(W * L['stamp_at'][0]), int(H * L['stamp_at'][1])
	else: cx, cy = jx + int(CHEST[0] * s) + int(W * L['stamp_dx']), jy + int(CHEST[1] * s) + int(H * L['stamp_dy'])
	im.alpha_composite(st, (cx - st.width // 2, cy - st.height // 2))
	return im.convert('RGB')


## 4:3 封面在 B 站动态里会被裁成 16:9（小画布 y 37～263 以外切掉），标题、识别框、读数窗都挤在中间这一条；
## 横幅和伸缩门放在会被切掉的上下两条里。
L43 = dict(bg_x=0.5, art=dict(jh_s=0.78, face=(0.755, 0.37), stamp_dx=0.04, stamp_dy=-0.045),
	photo=dict(jh_s=1.9, face=(0.73, 0.46), stamp_at=(0.87, 0.67), label=28, cam=None, cam_low=True), title=(16, 40), t_small=28, t_big=56, tag_inline=True,
	lines=['校园', '档案馆'], sub_px=42, sub_gap=7, sub_pad=4, stamp_px=42,
	bar_h=88, bar_pad=6, lcd_h=40, lcd_px=42, gate=24, banner=(16, 22, -1.2), cam=(282, 42))
L11 = dict(bg_x=0.3, art=dict(jh_s=0.50, face=(0.76, 0.36), stamp_dx=0.02, stamp_dy=-0.02),
	photo=dict(jh_s=1.15, face=(0.775, 0.47), stamp_at=(0.84, 0.72), label=14), title=(8, 14), t_small=14, t_big=42,
	lines=['校园', '档案馆'], sub_px=28, sub_gap=6, sub_pad=3, stamp_px=28,
	bar_h=50, bar_pad=6, lcd_h=32, lcd_px=28)


# ───────────── 视频封面（B 站视频的封面，不是 Toy 封面）─────────────
## 照前作 meme/美术/_工具/视频封面.py 的版式：就是游戏界面——左边监控屏里是嘉豪，右边档案电脑屏铺成底色写大字。
## 前作那张是游戏截图；这里直接拿校园版的机器美术（campus/Art/cctv、archive、pc）拼，屏幕里的画面按 Toy 封面那套画：
## 校门口监控、嘉豪原梗照片 + 白描边红光、识别框、「伪人」章。和视频标题《寻找伪人，但只识别到口罩！》对上：
## 识别框只框口罩，标签「识别到：口罩」；读数窗还是系列招牌「未识别到人脸」。
## 右边档案屏用校服蓝（前作是靛紫），大字「只识别到 / 口罩！」，上面「校园档案馆」、下面红底「寻找伪人」。
## 左下（播放量）和右下（时长）会被 B 站挡住：那里只有机器的按钮和读数窗，不放要紧的东西。
VK = 4                                                        # 一个游戏像素 = 4 个真像素（1920 / 480）
WALL = (16, 14, 29)
MASK_BOX = (222, 240, 404, 352)                               # 照片里口罩那一块（眼睛下面到下巴）
V_RED = (240, 60, 66); V_EDGE = (14, 22, 18)
BOARD = (40, 76, 58); BOARD_DOT = (48, 88, 68)          # 游戏开机画面的黑板绿


def feed_shot(W, H, k, face, s, stamp_at, banner_y=None):
	"""监控屏里的画面（高清，W×H）：校门口 + 嘉豪照片，识别框只框口罩。"""
	P = PERSONS['photo']; FACE_C = P['face_c']
	im = cctv((W, H), 0.5)
	jh = jiahao(P, s)
	jx = int(W * face[0] - FACE_C[0] * s); jy = int(H * face[1] - FACE_C[1] * s)
	line, shade = sticker(jh, W, H, (jx, jy), k)
	im = im.filter(ImageFilter.GaussianBlur(1.5 * k))
	im = Image.composite(Image.blend(im, Image.new('RGBA', (W, H), (6, 10, 26, 255)), 0.45), im, shade)
	if banner_y is not None:                                  # 校门上挂的红横幅（Toy 封面那条）
		b = banner(W // k + 40, 22, '热烈欢迎同学们返校', 14)
		b = b.resize((b.width * k, b.height * k), Image.NEAREST).rotate(-1.5, resample=Image.BICUBIC, expand=True)
		im.alpha_composite(b, ((W - b.width) // 2, banner_y))
	im = scanlines(im, k)
	im = vignette(im, 0.4)
	im = Image.alpha_composite(im, line)
	pl = Image.new('RGBA', (W, H), (0, 0, 0, 0)); pl.alpha_composite(jh, (jx, jy))
	im = Image.alpha_composite(im, pl)
	ov = Image.new('RGBA', (W, H), (0, 0, 0, 0)); dd = ImageDraw.Draw(ov)
	for y in range(0, H, k): dd.line([(0, y), (W, y)], fill=(0, 0, 0, 18))
	ov.putalpha(Image.composite(ov.getchannel('A'), Image.new('L', (W, H), 0), pl.getchannel('A')))
	im = Image.alpha_composite(im, ov)
	box = tuple(int(v) for v in (jx + MASK_BOX[0] * s, jy + MASK_BOX[1] * s, jx + MASK_BOX[2] * s, jy + MASK_BOX[3] * s))
	im = Image.alpha_composite(im, scan_band(W, H, box[1] + int((box[3] - box[1]) * 0.7), box[0], box[2], k, int((box[3] - box[1]) * 0.5)))
	px = Image.new('RGBA', (W // k, H // k), (0, 0, 0, 0)); d = ImageDraw.Draw(px); d.fontmode = '1'
	b = tuple(v // k for v in box)
	face_box(d, b, 2)
	lab = '识别到：口罩'; lw = int(d.textlength(lab, font=font(14)))
	lx = b[2] - lw - 7                                        # 标签挂在框右下、往左伸，右边留给「伪人」章
	d.rectangle((lx, b[3] + 3, b[2], b[3] + 22), fill=RED + (255,))
	d.rectangle((lx, b[3] + 3, b[2], b[3] + 3), fill=(236, 90, 84, 255))
	text(d, (lx + 4, b[3] + 5), lab, 14, WHITE + (255,))
	im = Image.alpha_composite(im, px.resize((W, H), Image.NEAREST))
	st = stamp('伪人', 28)
	st = st.resize((st.width * k, st.height * k), Image.NEAREST).rotate(-12, resample=Image.BICUBIC, expand=True)
	cx, cy = int(W * stamp_at[0]), int(H * stamp_at[1])
	im.alpha_composite(st, (cx - st.width // 2, cy - st.height // 2))
	return im


def v_words(lines, width, edge=1):
	"""游戏像素大小的字层（width×270，最后 ×4）：每行 ([(字, 颜色), ...], 字号倍数, 中心 x, 顶 y)。
	每个字描一圈 1 格深色边，再往右下压几格影子（同前作视频封面）。"""
	layer = Image.new('RGBA', (width, 270), (0, 0, 0, 0)); d = ImageDraw.Draw(layer); d.fontmode = '1'
	for segs, mul, cx, top in lines:
		f = font(14 * mul)
		full = ''.join(t for t, _ in segs)
		l, t, r, b = f.getbbox(full)
		x = cx - (r - l) // 2 - l; yy = top - t
		for passes in ('shadow', 'edge', 'fill'):
			xx = x
			for tx_, col in segs:
				if passes == 'shadow':
					for dx, dy in [(2, 2), (3, 3), (2, 3), (3, 2), (4, 4), (5, 5)]:
						d.text((xx + dx, yy + dy), tx_, font=f, fill=V_EDGE)
				elif passes == 'edge':
					for dx in range(-edge, edge + 1):
						for dy in range(-edge, edge + 1):
							if dx or dy: d.text((xx + dx, yy + dy), tx_, font=f, fill=V_EDGE)
				else:
					d.text((xx, yy), tx_, font=f, fill=col)
				xx += f.getlength(tx_)
	return layer.resize((width * VK, 270 * VK), Image.NEAREST)


def v_plate(width, word, mul, cx, top):
	"""红底白字的小牌子（「寻找伪人」），带深色边和影子。"""
	layer = Image.new('RGBA', (width, 270), (0, 0, 0, 0)); d = ImageDraw.Draw(layer); d.fontmode = '1'
	f = font(14 * mul); w_ = int(d.textlength(word, font=f)); pad = 3
	x0 = cx - w_ // 2 - pad; x1 = cx + w_ // 2 + pad; y0 = top; y1 = top + 14 * mul + pad * 2
	d.rectangle((x0 + 3, y0 + 3, x1 + 3, y1 + 3), fill=V_EDGE)
	d.rectangle((x0 - 1, y0 - 1, x1 + 1, y1 + 1), fill=V_EDGE)
	d.rectangle((x0, y0, x1, y1), fill=RED); d.rectangle((x0, y0, x1, y0), fill=(236, 90, 84))
	d.text((x0 + pad, y0 + pad), word, font=f, fill=WHITE)
	return layer.resize((width * VK, 270 * VK), Image.NEAREST)


def monitor(canvas, gx, gy, shot, lcd='未识别到人脸'):
	"""把校园版监控屏（270×266 游戏像素）放到 canvas 的 (gx, gy) 游戏像素处：屏里是 shot，读数窗写 lcd，灯都亮着。"""
	A = CAMPUS + '/Art/cctv/'
	canvas.alpha_composite(shot, ((gx + 16) * VK, (gy + 16) * VK))
	for f in ('monitor_frame.png', 'monitor_display_on.png', 'monitor_lamps_on.png'):
		im = Image.open(A + f).convert('RGBA')
		canvas.alpha_composite(im.resize((im.width * VK, im.height * VK), Image.NEAREST), (gx * VK, gy * VK))
	d = ImageDraw.Draw(canvas)
	f = ImageFont.truetype(FONT, 11 * VK)
	d.text(((gx + 64) * VK, (gy + 236) * VK), lcd, font=f, fill=(150, 236, 170, 255))


def video_169(top='校园', bottom='伪人'):
	"""16:9（作者：要大字、少字，像前作那样简洁）：左边监控屏里只有嘉豪一个人撑满屏，右边档案屏只有上白下红两行四个巨字。"""
	c = Image.new('RGBA', (480 * VK, 270 * VK), WALL + (255,))
	monitor(c, 2, 2, plain_shot(242 * VK, 212 * VK, VK, face=(0.5, 0.47), s=2.6))
	A = CAMPUS + '/Art/'
	for f, at in (('archive/archive_frame.png', (272, 2)), ('pc/pc_case.png', (272, 220)), ('pc/pc_case_leds_on.png', (272, 220))):
		im = Image.open(A + f).convert('RGBA')
		c.alpha_composite(im.resize((im.width * VK, im.height * VK), Image.NEAREST), (at[0] * VK, at[1] * VK))
	sx, sy, sw, sh = 280, 10, 190, 194                        # 档案屏铺成黑板绿 + 细点纹（作者：换成主题绿）
	scr = Image.new('RGBA', (sw, sh), BOARD + (255,)); d = ImageDraw.Draw(scr)
	for y in range(0, sh, 3):
		for x in range((y // 3) % 2 * 2, sw, 4): d.point((x, y), fill=BOARD_DOT + (255,))
	c.alpha_composite(scr.resize((sw * VK, sh * VK), Image.NEAREST), (sx * VK, sy * VK))
	c.alpha_composite(v_words([([(top, WHITE)], 6, 368, 22), ([(bottom, V_RED)], 8, 370, 108)], 480, edge=2))   # 字号、位置同前作
	return c.convert('RGB')


def video_43(top='校园', bottom='伪人'):
	"""4:3：监控屏单独放中间，一行「上白 + 下红」四个字压在顶上（同前作），嘉豪往下放，脸不被字挡。"""
	c = Image.new('RGBA', (360 * VK, 270 * VK), WALL + (255,))
	monitor(c, 45, 2, plain_shot(242 * VK, 212 * VK, VK, face=(0.5, 0.63), s=2.3))
	c.alpha_composite(v_words([([(top, WHITE), (bottom, V_RED)], 6, 180, 14)], 360, edge=2))
	return c.convert('RGB')


def plain_shot(W, H, k, face, s):
	"""视频封面的监控画面：只有嘉豪一个人（照片放大撑满屏），校门口背景压暗，一层很淡的扫描线。"""
	P = PERSONS['photo']; FACE_C = P['face_c']
	im = cctv((W, H), 0.5).filter(ImageFilter.GaussianBlur(1.5 * k))
	jh = jiahao(P, s)
	jx = int(W * face[0] - FACE_C[0] * s); jy = int(H * face[1] - FACE_C[1] * s)
	line, shade = sticker(jh, W, H, (jx, jy), k)
	im = Image.composite(Image.blend(im, Image.new('RGBA', (W, H), (6, 10, 26, 255)), 0.45), im, shade)
	im = vignette(im, 0.4)
	im = Image.alpha_composite(im, line)
	im.alpha_composite(jh, (jx, jy))
	return scanlines(im, k, 16)

WORDS = '未识别到人脸！'

if __name__ == '__main__':
	for who, tag in (('photo', ''), ('art', '_备选_游戏画版')):
		make(1200, 900, 3, L43, WORDS, who).save(OUT + f'/封面_4比3_1200x900{tag}.png')
		make(500, 500, 2, L11, WORDS, who).save(OUT + f'/图标_1比1_500x500{tag}.png')
	for words, tag in ((('校园', '伪人'), ''), (('嘉豪', '伪人'), '_嘉豪伪人')):
		video_169(*words).save(OUT + f'/视频封面_16比9_1920x1080{tag}.png')
		video_43(*words).save(OUT + f'/视频封面_4比3_1440x1080{tag}.png')
	print('ok', OUT)
