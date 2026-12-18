package net.kdt.patchjna;

import java.lang.reflect.*;
import java.util.concurrent.atomic.AtomicBoolean;

/** Deliver UIKit input on the Minecraft client executor using the 26.4 API. */
public final class AzaleaPointer {
    private static final AtomicBoolean started = new AtomicBoolean();
    private static native void enable(boolean on);
    private static native void grab(boolean value);
    private Method keyPress, grabbed, textInput, scroll;
    private Field keyboard, gui;
    private Method screen;
    private Class<?> creativeInventory;
    private int screenMode = -1;
    private final AzaleaJoin join = new AzaleaJoin();
    private static native void creative(int mode);
    private Constructor<?> keyEvent;
    private boolean lastGrab;
    private final AtomicBoolean checking = new AtomicBoolean();
    private static native void take(double[] event);
    private final Method instance, execute, window, handle, width, height, move, click;
    private final Field mouse;
    private final Constructor<?> info;
    private double lastX, lastY;
    private boolean positioned;
    private volatile boolean stopped;

    AzaleaPointer(Class<?> game, Class<?> button) throws ReflectiveOperationException {
        instance = game.getMethod("getInstance");
        execute = game.getMethod("execute", Runnable.class);
        window = game.getMethod("getWindow");
        Class<?> type = window.getReturnType();
        handle = type.getMethod("handle");
        width = type.getMethod("getScreenWidth");
        height = type.getMethod("getScreenHeight");
        mouse = game.getField("mouseHandler");
        move = mouse.getType().getMethod("onMove", long.class, double.class, double.class, double.class, double.class);
        click = mouse.getType().getMethod("onButton", long.class, button, int.class);
        try {
            scroll = mouse.getType().getMethod("onScroll", long.class, double.class, double.class);
        } catch (NoSuchMethodException ignored) {
            // Earlier mouse handlers can still deliver clicks and motion.
        }
        try {
            gui = game.getField("gui");
            creativeInventory = Class.forName("net.minecraft.client.gui.screens.inventory.CreativeModeInventoryScreen",
                false, game.getClassLoader());
            screen = gui.getType().getMethod("screen");
        } catch (ReflectiveOperationException ignored) {
            // Legacy games use cursor-grab state alone.
        }
        info = button.getConstructor(int.class, int.class);
        // Optional for earlier builds: keep the mouse operational if key APIs differ.
        try {
            grabbed = mouse.getType().getMethod("isMouseGrabbed");
            Class<?> event = Class.forName("net.minecraft.client.input.KeyEvent", false, game.getClassLoader());
            keyboard = game.getField("keyboardHandler");
            keyEvent = event.getConstructor(int.class,int.class,int.class,boolean.class);
            keyPress = keyboard.getType().getMethod("keyPress", long.class,int.class,event);
        } catch (ReflectiveOperationException ex) {
            System.err.println("[AzaleaInput] Keyboard unavailable: " + ex);
        }
        if (keyboard != null) {
            try {
                textInput = keyboard.getType().getMethod("textInput", long.class, String.class);
            } catch (ReflectiveOperationException ex) {
                System.err.println("[AzaleaInput] Text input unavailable: " + ex);
            }
        }
    }

    static void start(ClassLoader loader) {
        if (!started.compareAndSet(false, true)) return;
        Thread thread = new Thread(() -> {
            try {
                AzaleaPointer bridge = new AzaleaPointer(
                    Class.forName("net.minecraft.client.Minecraft", false, loader),
                    Class.forName("net.minecraft.client.input.MouseButtonInfo", false, loader));
                System.loadLibrary("AzaleaPointer");
                enable(true);
                System.out.println("[AzaleaPointer] Game mouse connected");
                try {
                    double[] data = new double[5];
                    while (!bridge.stopped) {
                        take(data);
                        bridge.submit(data[0], data[1], (int)data[2], data[3] != 0, (int)data[4]);
                    }
                } finally { enable(false); }
            } catch (Throwable error) {
                System.err.println("[AzaleaPointer] Using SDL fallback: " + error);
            }
        }, "Azalea mouse");
        thread.setDaemon(true);
        thread.start();
    }

    void submit(double u, double v, int button, boolean down, int mods) throws ReflectiveOperationException {
        Object game = instance.invoke(null);
        if (game == null) return;
        if (button == -4 && !checking.compareAndSet(false, true)) {
            join.checkExecutor(System.nanoTime());
            return;
        }
        execute.invoke(game, (Runnable)() -> {
            if (button == -4) checking.set(false);
            if (stopped) return;
            try {
                Object win = window.invoke(game), target = mouse.get(game);
                if (win == null || target == null) return;
                long id = (Long)handle.invoke(win);
                int w = (Integer)width.invoke(win), h = (Integer)height.invoke(win);
                if (id == 0 || w <= 0 || h <= 0) return;
                if (grabbed != null) {
                    boolean now = (Boolean) grabbed.invoke(target);
                    if (now != lastGrab) {
                        lastGrab = now;
                        positioned = false;
                        grab(now);
                    }
                }
                if (screen != null && (button == -4 || !lastGrab)) {
                    try {
                        Object current = screen.invoke(gui.get(game));
                        join.sample(current, System.nanoTime());
                        int mode = creativeInventory.isInstance(current) ? 1 : 0;
                        if (mode != screenMode) creative(screenMode = mode);
                    } catch (ReflectiveOperationException | NullPointerException unavailable) {
                        screen = null;
                        creative(-1);
                    }
                }
                if (button == -4) return;
                if (button == -6) {
                    if (scroll != null) scroll.invoke(target, id, u, v);
                    return;
                }
                if (button == -5) {
                    if (textInput != null) {
                        try {
                            textInput.invoke(keyboard.get(game), id, new String(Character.toChars((int)u)));
                        } catch (ReflectiveOperationException ex) {
                            System.err.println("[AzaleaInput] Text delivery failed: " + ex.getClass().getName());
                        }
                    }
                    return;
                }
                if (button == -2) {
                    if (keyPress != null) {
                        Object event = keyEvent.newInstance((int)u,(int)v,mods,false);
                        keyPress.invoke(keyboard.get(game), id, down ? 1 : 0, event);
                    }
                    return;
                }
                if (button == -3) {
                    if (lastGrab) {
                        if (!positioned) { lastX = w/2.0; lastY = h/2.0; positioned = true; }
                        lastX += u;
                        lastY += v;
                        move.invoke(target,id,lastX,lastY,u,v);
                    }
                    return;
                }
                double x = Math.min(w-1, u*w), y = Math.min(h-1, v*h);
                if (!lastGrab) move.invoke(target, id, x, y, positioned ? x-lastX : 0.0, positioned ? y-lastY : 0.0);
                if (!lastGrab) {
                    positioned = true;
                    lastX = x;
                    lastY = y;
                }
                if (button >= 0) {
                    int code = button == 1 ? 3 : button == 2 ? 2 : button + 1;
                    click.invoke(target, id, info.newInstance(code, mods), down ? 1 : 0);
                }
            } catch (ReflectiveOperationException error) {
                stopped = true;
                enable(false);
                error.printStackTrace();
            }
        });
    }
}
