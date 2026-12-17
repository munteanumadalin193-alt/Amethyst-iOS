package net.kdt.patchjna;

import java.lang.reflect.*;
import java.util.concurrent.atomic.AtomicBoolean;

/** Deliver UIKit input on the Minecraft client executor using the 26.4 API. */
public final class AzaleaPointer {
    private static final AtomicBoolean started = new AtomicBoolean();
    private static native void enable(boolean on);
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
        info = button.getConstructor(int.class, int.class);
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
                    double[] data = new double[4];
                    while (!bridge.stopped) {
                        take(data);
                        bridge.submit(data[0], data[1], (int)data[2], data[3] != 0);
                    }
                } finally { enable(false); }
            } catch (Throwable error) {
                System.err.println("[AzaleaPointer] Using SDL fallback: " + error);
            }
        }, "Azalea mouse");
        thread.setDaemon(true);
        thread.start();
    }

    void submit(double u, double v, int button, boolean down) throws ReflectiveOperationException {
        Object game = instance.invoke(null);
        if (game == null) return;
        execute.invoke(game, (Runnable)() -> {
            if (stopped) return;
            try {
                Object win = window.invoke(game), target = mouse.get(game);
                if (win == null || target == null) return;
                long id = (Long)handle.invoke(win);
                int w = (Integer)width.invoke(win), h = (Integer)height.invoke(win);
                if (id == 0 || w <= 0 || h <= 0) return;
                double x = Math.min(w-1, u*w), y = Math.min(h-1, v*h);
                move.invoke(target, id, x, y, positioned ? x-lastX : 0.0, positioned ? y-lastY : 0.0);
                if (!positioned) System.out.println("[AzaleaPointer] First movement " + w + "x" + h);
                positioned = true;
                lastX = x;
                lastY = y;
                if (button >= 0) {
                    int code = button == 1 ? 3 : button == 2 ? 2 : button + 1;
                    click.invoke(target, id, info.newInstance(code, 0), down ? 1 : 0);
                    System.out.println("[AzaleaPointer] onButton " + code + " down=" + down + " at " + x + "," + y);
                }
            } catch (ReflectiveOperationException error) {
                stopped = true;
                enable(false);
                error.printStackTrace();
            }
        });
    }
}
