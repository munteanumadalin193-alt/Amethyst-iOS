package net.kdt.patchjna;

import java.lang.reflect.Field;
import java.lang.reflect.Method;

/** Observe 26.4 connection progress on the client executor without reading packet data. */
final class AzaleaJoin {
    private static final long SECOND = 1_000_000_000L;
    private final String connectClass;
    private Field connection;
    private Method packetListener;
    private boolean unavailable;
    private String phase;
    private long started, nextReport;
    private volatile long lastSample;
    private volatile boolean active;
    private long nextWarning;

    AzaleaJoin() {
        this("net.minecraft.client.gui.screens.ConnectScreen");
    }

    AzaleaJoin(String connectClass) {
        this.connectClass = connectClass;
    }

    private String stage(Object screen) {
        if (unavailable) return "connection";
        try {
            if (connection == null) {
                connection = screen.getClass().getDeclaredField("connection");
                connection.setAccessible(true);
                packetListener = connection.getType().getMethod("getPacketListener");
            }
            Object channel = connection.get(screen);
            if (channel == null) return "resolving or connecting";
            Object listener = packetListener.invoke(channel);
            if (listener == null) return "socket connected";
            switch (listener.getClass().getSimpleName()) {
                case "ClientHandshakePacketListenerImpl": return "login";
                case "ClientConfigurationPacketListenerImpl": return "server configuration";
                case "ClientPacketListener": return "loading world";
                default: return "protocol negotiation";
            }
        } catch (ReflectiveOperationException | RuntimeException ex) {
            // Modded clients can replace ConnectScreen internals. Never disable input.
            unavailable = true;
            return "connection";
        }
    }

    void sample(Object screen, long now) {
        if (screen == null || !screen.getClass().getName().equals(connectClass)) {
            if (active) {
                active = false;
                System.out.println("[AzaleaJoin] left connection screen after " + (now-started)/SECOND + "s");
                phase = null;
            }
            return;
        }
        if (active && now-lastSample < SECOND) return;
        lastSample = now;
        if (!active) {
            started = now;
            active = true;
        }
        String current = stage(screen);
        if (!current.equals(phase) || now-nextReport >= 0) {
            phase = current;
            nextReport = now + 15*SECOND;
            System.out.println("[AzaleaJoin] " + (now-started)/SECOND + "s " + current);
        }
    }

    // The input reader can still report a blocked client executor.
    void checkExecutor(long now) {
        if (active && now-lastSample >= 10*SECOND && (nextWarning == 0 || now-nextWarning >= 0)) {
            nextWarning = now + 15*SECOND;
            System.out.println("[AzaleaJoin] no client update for " + (now-lastSample)/SECOND + "s");
        }
    }
}
