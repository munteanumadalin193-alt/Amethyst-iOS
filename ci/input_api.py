"""Inspect public launcher metadata and input API signatures. Never distribute the game jar."""
import hashlib, json, subprocess, tempfile, urllib.request, zipfile, re

def get(url, sha=None):
    if not url.startswith(('https://piston-meta.mojang.com/', 'https://piston-data.mojang.com/')):
        raise ValueError(url)
    data=urllib.request.urlopen(url, timeout=60).read()
    if sha and hashlib.sha1(data).hexdigest()!=sha:
        raise ValueError("SHA1 mismatch")
    return data

versions=json.loads(get('https://piston-meta.mojang.com/mc/game/version_manifest_v2.json'))
v=next(x for x in versions['versions'] if x['id']=='26.4')
client=json.loads(get(v['url'],v['sha1']))['downloads']['client']
with tempfile.TemporaryDirectory() as tmp:
    jar=tmp+'/client.jar'
    with open(jar,'wb') as f:
        f.write(get(client['url'],client['sha1']))
    with zipfile.ZipFile(jar) as z:
        targets=[]
        for name in z.namelist():
            if not name.endswith('.class'): continue
            data=z.read(name)
            if b'org/lwjgl/sdl/SDLEvents' in data or b'org/lwjgl/sdl/SDLMouse' in data:
                print('SDL API',name, sorted(set(x.decode() for x in re.findall(rb'SDL_[A-Za-z0-9_]+',data))))
                targets.append(name[:-6])
            if name.endswith(('/Minecraft.class','/MouseHandler.class','/MouseButtonEvent.class','/MouseButtonInfo.class','/GuiEventListener.class','/Window.class','/Screen.class')):
                targets.append(name[:-6])
        for cls in sorted(set(targets)):
            out=subprocess.check_output(['javap','-classpath',jar,'-p',cls],text=True)
            print(cls)
            for line in out.splitlines():
                if re.search(r'(?i)mouse|cursor|handle\(|windowid|onscroll|onmove|onbutton|screen;|getinstance\(|guiScaled|getWidth\(|getHeight\(|getWindow\(|pollEvent|eventWatch|sdlEvent|dispatchEvent',line):
                    print(line)
