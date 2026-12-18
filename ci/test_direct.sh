#!/bin/bash
set -euo pipefail
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/classes"
cat > "$work/MouseButtonInfo.java" <<'JAVA'
package net.minecraft.client.input;
public class MouseButtonInfo {
    public final int code;
    public MouseButtonInfo(int code, int mods) { this.code=code; }
}
JAVA
cat > "$work/KeyEvent.java" <<'JAVA'
package net.minecraft.client.input;
public class KeyEvent {
    public final int scan,code,mods;
    public KeyEvent(int scan,int code,int mods,boolean repeat) {
        this.scan=scan; this.code=code; this.mods=mods;
    }
}
JAVA
cat > "$work/SDLEventHandler.java" <<'JAVA'
package com.mojang.blaze3d.platform;
public class SDLEventHandler {}
JAVA
cat > "$work/Minecraft.java" <<'JAVA'
package net.minecraft.client;
import net.minecraft.client.input.MouseButtonInfo;
import java.util.concurrent.*;
public class Minecraft {
    static final Minecraft game = new Minecraft();
    public Minecraft mouseHandler = this, keyboardHandler = this;
    static int keys, looks, scrolls;
    public void onScroll(long window,double x,double y) {
        if (window!=702 || x!=0 || y!=-2) throw new AssertionError("scroll");
        scrolls++;
    }
    static int[] expected = {225,26,26,225,60,60,62,62,4,4,22,22,7,7,44,44,42,42,40,40};
    static StringBuilder typed = new StringBuilder();
    public void textInput(long window, String text) {
        if (window!=702 || keys!=16) throw new AssertionError("text ordering");
        typed.append(text);
    }
    public boolean isMouseGrabbed() { return clicks==2; }
    public void keyPress(long win, int action, net.minecraft.client.input.KeyEvent event) {
        if (win!=702 || event.scan!=expected[keys] || (keys<3 ? 1 : 0)!=event.mods)
            throw new AssertionError("key " + keys + " got " + event.scan + " mods " + event.mods);
        if (action != (keys<4 ? (keys<2 ? 1:0) : 1-keys%2)) throw new AssertionError("release");
        if (event.scan==26 && event.code!=119) throw new AssertionError("W keycode");
        keys++;
    }
    static BlockingQueue<Runnable> tasks = new LinkedBlockingQueue<>();
    public static Minecraft getInstance() { return game; }
    public Minecraft getWindow() { return game; }
    public void execute(Runnable job) { tasks.add(job); }
    public long handle() { return 702; }
    public int getScreenWidth() { return 900; }
    public int getScreenHeight() { return 400; }
    static int clicks, moves;
    public void onMove(long window,double x,double y,double dx,double dy) {
        if (clicks==2 && dx==12 && dy==-9) { looks++; return; }
        if (window!=702 || x!=450 || y!=180) throw new AssertionError("position");
        moves++;
    }
    public void onButton(long window, MouseButtonInfo info, int down) {
        if (window!=702 || info.code!=1 || down!=1-clicks || moves==0) throw new AssertionError("button");
        clicks++;
    }
    static native boolean simulate();
    public static void main(String[] args) throws Exception {
        System.loadLibrary("AzaleaPointer");
        Class.forName("com.mojang.blaze3d.platform.SDLEventHandler");
        for (int i=0; !simulate(); i++) {
            if(i>200) throw new AssertionError("queue not ready");
            Thread.sleep(10);
        }
        while (clicks<2 || keys<expected.length || looks<1 || scrolls<1) {
            Runnable job=tasks.poll(3,TimeUnit.SECONDS);
            if(job==null) throw new AssertionError("lost input");
            job.run();
        }
        if (!typed.toString().equals("Hello /ț😀 play.example.net:25565"))
            throw new AssertionError("typed text mismatch");
        System.out.println("Passed Java agent text, Unicode, address paste, backspace and return");
        System.out.println("Passed Java agent + JNI mouse, camera, WASD, Shift, F3, F5 and space delivery");
    }
}
JAVA
cat > "$work/submit.m" <<'OBJC'
#import "AzaleaGamePointer.h"
#include <jni.h>
JNIEXPORT jboolean JNICALL Java_net_minecraft_client_Minecraft_simulate(JNIEnv *env,jclass cls) {
    @autoreleasepool {
        if (!AzaleaSubmit(.5,.45,-1,NO)) return JNI_FALSE;
        AzaleaSubmit(0,-2,-6,NO);
        AzaleaSubmit(0,0,0,YES);
        AzaleaSubmit(0,0,0,NO);
        AzaleaSubmit(340,0,-2,YES);
        AzaleaSubmit(87,0,-2,YES);
        AzaleaSubmit(87,0,-2,YES);
        unsigned char state[512]={0};
        Class<AzaleaPointerSink> sink = (Class<AzaleaPointerSink>)NSClassFromString(@"AzaleaGamePointer");
        if ([sink mergeKeys:state count:512]!=1 || !state[225] || !state[26]) abort();
        AzaleaSubmit(87,0,-2,NO);
        [sink releaseKeys];
        int keys[]={292,294,65,83,68,32};
        for (int i=0;i<6;i++) {
            AzaleaSubmit(keys[i],0,-2,YES);
            AzaleaSubmit(keys[i],0,-2,NO);
        }
        AzaleaSubmit(12,-9,-3,NO);
        if (!AzaleaText(@"H")) abort();
        AzaleaText(@"ello /ț😀 ");
        AzaleaText(@"play.example.net:25565\r\n");
        AzaleaSubmit(259,0,-2,YES);
        AzaleaSubmit(259,0,-2,NO);
        AzaleaSubmit(257,0,-2,YES);
        AzaleaSubmit(257,0,-2,NO);
        return JNI_TRUE;
    }
}
OBJC
xcrun --sdk macosx clang -fobjc-arc -framework Foundation -dynamiclib \
    -I"$JAVA_HOME/include" -I"$JAVA_HOME/include/darwin" -INatives \
    Natives/AzaleaGamePointer.m "$work/submit.m" -o "$work/libAzaleaPointer.dylib"
"$JAVA_HOME/bin/javac" -d "$work/classes" "$work"/*.java
"$JAVA_HOME/bin/java" "-javaagent:$1" -Dazalea.gameMouse=true "-Djava.library.path=$work" -cp "$work/classes" net.minecraft.client.Minecraft
bash ci/test_descriptor_pool.sh "$1"
