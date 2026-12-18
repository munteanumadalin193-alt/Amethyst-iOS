package net.kdt.patchjna;

import java.io.ByteArrayOutputStream;
import java.io.PrintStream;

public final class JoinSmoke {
    private JoinSmoke connection;
    private Object listener;
    public Object getPacketListener() { return listener; }
    public static final class ClientHandshakePacketListenerImpl {}
    public static final class ClientConfigurationPacketListenerImpl {}
    public static final class ClientPacketListener {}

    public static void main(String[] args) throws Exception {
        long second = 1_000_000_000L;
        PrintStream stdout = System.out;
        ByteArrayOutputStream bytes = new ByteArrayOutputStream();
        try {
            System.setOut(new PrintStream(bytes, true, "UTF-8"));
            AzaleaJoin join = new AzaleaJoin(JoinSmoke.class.getName());
            JoinSmoke screen = new JoinSmoke();
            join.sample(screen, 0);
            screen.connection = screen;
            screen.listener = new ClientHandshakePacketListenerImpl();
            join.sample(screen, second);
            screen.listener = new ClientConfigurationPacketListenerImpl();
            join.sample(screen, 2*second);
            join.sample(screen, 3*second);
            join.checkExecutor(14*second);
            join.checkExecutor(15*second);
            screen.listener = new ClientPacketListener();
            join.sample(screen, 16*second);
            join.sample(null, 17*second);
            join.checkExecutor(40*second);
            AzaleaJoin modded = new AzaleaJoin(Object.class.getName());
            modded.sample(new Object(), 0);
        } finally {
            System.setOut(stdout);
        }
        String log = bytes.toString("UTF-8");
        String[] states = {"resolving or connecting", "login", "server configuration", "no client update",
                           "loading world", "left connection screen", "0s connection"};
        String[] lines = log.split("\\r?\\n");
        if (lines.length != states.length) throw new AssertionError(log);
        for (int i=0; i<states.length; i++) if (!lines[i].contains(states[i])) throw new AssertionError(log);
        System.out.println("Passed join stages, stalled executor, throttling and modded fallback");
    }
}
