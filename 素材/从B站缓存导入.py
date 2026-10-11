"""把 B 站 Mac 客户端缓存（~/Movies/bilibili/<id>/）里的视频导进 原视频/，用视频标题当文件名。
客户端的 .m4s 前面多了 9 个字节的「000000000」，去掉才是正常的 mp4；导入时自动处理。
  python3 从B站缓存导入.py            只导最近 2 天缓存的
  python3 从B站缓存导入.py 7          最近 7 天
每个视频出两个文件：<标题>.m4a（声音，给 分离bgm.sh 用）和 <标题>.mp4（画面+声音，用来截图）。已经有的跳过。"""
import os, sys, json, time, re, subprocess
HERE=os.path.dirname(os.path.abspath(__file__)); SRC=os.path.expanduser('~/Movies/bilibili'); OUT=HERE+'/原视频'
days=float(sys.argv[1]) if len(sys.argv)>1 else 2
def clean(p,tmp):
    with open(p,'rb') as f: head=f.read(9); rest=f.read()
    open(tmp,'wb').write(rest if head==b'000000000' else head+rest)
for d in sorted(os.listdir(SRC)):
    info=f'{SRC}/{d}/videoInfo.json'
    if not os.path.exists(info) or time.time()-os.path.getmtime(info)>days*86400: continue
    j=json.load(open(info)); title=re.sub(r'[\\/:*?"<>|]','_',j.get('title',d)).strip()
    m4s=sorted(f for f in os.listdir(f'{SRC}/{d}') if f.endswith('.m4s'))
    audio=[f for f in m4s if '-30280' in f or '-30216' in f or '-30232' in f] or m4s[-1:]
    video=[f for f in m4s if f not in audio]
    a_tmp,v_tmp=f'{OUT}/.a.mp4',f'{OUT}/.v.mp4'
    if not os.path.exists(f'{OUT}/{title}.m4a'):
        clean(f'{SRC}/{d}/{audio[0]}',a_tmp)
        subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-i',a_tmp,'-c','copy',f'{OUT}/{title}.m4a'],check=True)
        print('声音:',title)
    if video and not os.path.exists(f'{OUT}/{title}.mp4'):
        clean(f'{SRC}/{d}/{audio[0]}',a_tmp); clean(f'{SRC}/{d}/{video[0]}',v_tmp)
        subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-i',v_tmp,'-i',a_tmp,'-c','copy',f'{OUT}/{title}.mp4'],check=True)
        print('视频:',title)
    for t in (a_tmp,v_tmp):
        if os.path.exists(t): os.remove(t)
