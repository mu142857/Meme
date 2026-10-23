"""导出前跑（bilibili/export_web.sh 会调）：网页版分包（作者 2026-10-12：手机上加载太久，先只下必需的）。
  python3 bilibili/分包.py presets      主包（Bilibili 预设）排除 Audio/music/（背景音乐另外下载）
      两个分出去的包由 bilibili/打包.gd 打：music.pck（音乐）、hd.pck（在按 1024 导入的工程拷贝里打的高清梗图）
  python3 bilibili/分包.py manifest <导出目录>   量 music.pck、hd.pck 的大小和 md5，写进 Data/packs.json（主包要带上它）
游戏里的下载和装包见 Shared/packs.gd。"""
import os, re, sys, glob, json, hashlib
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CFG = os.path.join(ROOT, 'export_presets.cfg')


def files(pattern, exts):
	out = []
	for f in sorted(glob.glob(os.path.join(ROOT, pattern), recursive=True)):
		if os.path.splitext(f)[1].lower() in exts and os.path.exists(f + '.import'):
			out.append('res://' + os.path.relpath(f, ROOT).replace(os.sep, '/'))
	return out


# 主包不带的：背景音乐（另外下载），还有只在电脑上用的测试工具（机器人试玩、各种检查、怪异总览、测试小人）。
# Data/test_visitors.json 只有调试场景 Scenes/test.tscn 用（校园版教学关不用了），留着也很小。
EXCLUDE = ['Audio/music/*', 'Scenes/playthrough.*', 'Scenes/soak.*', 'Scenes/*_check.*', 'Scenes/anomaly_gallery.*',
	'Scenes/test.*', 'Art/test/*', 'Data/test_dummy.json']


def presets():
	"""主包（Bilibili 预设）排除 Audio/music/；以前写的 Music、HD 预设删掉（两个包现在由 bilibili/打包.gd 打）。"""
	s = open(CFG, encoding='utf-8').read()
	m = re.search(r'^\[preset\.1\]', s, flags=re.M)
	if m:
		s = s[:m.start()].rstrip('\n') + '\n'
	s = re.sub(r'^exclude_filter=.*$', 'exclude_filter="%s"' % ', '.join(EXCLUDE), s, count=1, flags=re.M)
	open(CFG, 'w', encoding='utf-8').write(s)
	print('分包：主包排除 ' + '、'.join(EXCLUDE))


def manifest(out):
	d = {}
	for key in ['music', 'hd']:
		p = os.path.join(out, key + '.pck')
		b = open(p, 'rb').read()
		d[key] = {'file': key + '.pck', 'bytes': len(b), 'md5': hashlib.md5(b).hexdigest()}
	json.dump(d, open(os.path.join(ROOT, 'Data', 'packs.json'), 'w'), ensure_ascii=False, indent=1)
	print('分包：' + '，'.join('%s %.1f MB' % (k, v['bytes'] / 1048576) for k, v in d.items()))


if sys.argv[1] == 'presets':
	presets()
else:
	manifest(sys.argv[2])
