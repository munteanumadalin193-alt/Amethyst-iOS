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
    for cls in ['net.minecraft.client.MouseHandler','com.mojang.blaze3d.platform.SDLEventHandler','net.minecraft.client.input.MouseButtonInfo','com.mojang.blaze3d.platform.Window','net.minecraft.client.Minecraft']:
        code=subprocess.check_output(['javap','-classpath',jar,'-p','-c',cls],text=True)
        for block in code.split('\n\n'):
            title=block.splitlines()[0] if block else ''
            if cls.endswith(('.Window','.Minecraft')):
                if re.search(r' (getWindow|handle|window|.*Screen|getWidth|getHeight|getScreenWidth|getScreenHeight|.*creenWidth|.*creenHeight|.*indowHandle|.*andle|execute|.*creen|.*idth|.*eight)\(',title):
                    print("CALL", title)
            elif re.search(r' (onMove|onButton|handleMouseButtonEvent|handleMouseMotionEvent|isLeftMouse|isRightMouse|isMiddleMouse|pollEvents|refreshMouseState)\(',title):
                print("METHOD",title)
                print("REFS", [s.split('// ')[-1] for s in block.splitlines() if '// ' in s and re.search('Field |Method ',s)][:48])
                if 'isLeftMouse' in title or 'isRightMouse' in title or 'isMiddleMouse' in title or 'handleMouseButtonEvent' in title:
                    print("CONSTANTS",re.findall(r'iconst_\w+|bipush +\d+|if_icmp\w+|ifeq|ifne',block))
    for cls in ['com.mojang.blaze3d.platform.SDLEventHandler','net.minecraft.client.MouseHandler','net.minecraft.client.Minecraft','net.minecraft.util.thread.BlockableEventLoop']:
        code=subprocess.check_output(['javap','-classpath',jar,'-p','-c',cls],text=True)
        for block in code.split('\n\n'):
            title=block.splitlines()[0] if block else ''
            if re.search(r'lambda\$handleMouse| getScaled[XY]|getScaled.*[XY]| onMove\(| getWindowHandle\(| handleAccumulatedMovement| getScaledPosition',title):
                print('INPUT',title, [x.split('// ')[-1] for x in block.splitlines() if '// ' in x and 'Method ' in x])
            if ' void execute(' in title or 'class net.minecraft.client.Minecraft ' in title or 'class net.minecraft.util.thread.BlockableEventLoop' in title:
                print('EXECUTOR',title,block.splitlines()[1:2])
    for cls in ['net.minecraft.client.KeyboardHandler','net.minecraft.client.input.KeyEvent','com.mojang.blaze3d.platform.SDLEventHandler','net.minecraft.client.Minecraft','com.mojang.blaze3d.platform.InputConstants','net.minecraft.client.KeyMapping']:
        code=subprocess.check_output(['javap','-classpath',jar,'-p','-c',cls],text=True)
        for block in code.split('\n\n'):
            title=block.splitlines()[0] if block else ''
            if re.search(r'keyPress|handleKeyEvent|isKeyDown|isDown\(|isDebug|isShift|KeyEvent\(|getKey\(|keyboardHandler|setAll\(',title):
                print("KEYAPI",cls,title, [x.split('// ')[-1] for x in block.splitlines() if '// ' in x and 'Method ' in x][:32])
            for line in block.splitlines():
                if 'KeyboardHandler keyboardHandler;' in line: print("KEYFIELD",line)
    for cls in ['net.minecraft.client.input.KeyEvent','com.mojang.blaze3d.platform.SDLEventHandler','com.mojang.blaze3d.platform.InputConstants','net.minecraft.client.KeyboardHandler']:
        code=subprocess.check_output(['javap','-classpath',jar,'-p','-c','-constants',cls],text=True)
        for block in code.split('\n\n'):
            title=block.splitlines()[0] if block else ''
            for line in block.splitlines():
                if re.search(' (KEY_W|KEY_F3|KEY_F5|KEY_LSHIFT|KEY_LEFT_SHIFT|PRESS|RELEASE|REPEAT|KEY_SPACE|KEY_A) =',line): print('BIND',line)
            if 'getKeyAction(' in title or 'public net.minecraft.client.input.KeyEvent(' in title or 'void handleKeyEvent(' in title:
                print("BIND",title, [re.sub(r'^.*?: +','',line.strip(),count=1) for line in block.splitlines() if re.search('iconst|iload|Field |mod:|scancode:|key:|repeat:|KeyEvent.|valueOf',line)])
    for cls in ['net.minecraft.client.KeyboardHandler','com.mojang.blaze3d.platform.SDLEventHandler','net.minecraft.client.input.CharacterEvent','net.minecraft.client.gui.screens.Screen']:
        sub=subprocess.run(['javap','-classpath',jar,'-p','-c',cls],text=True,capture_output=True)
        for block in sub.stdout.split('\n\n'):
            title=block.splitlines()[0] if block else ''
            if re.search(r'(?i)charTyped|charInput|character|TextInput|TextEditing|codepoint|insertText|paste',title):
                print("TEXTAPI",title,[x.split('// ')[-1] for x in block.splitlines() if '// ' in x and ('Method ' in x or 'Field ' in x)][:25])
