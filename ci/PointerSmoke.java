package net.kdt.patchjna;

import net.minecraft.client.input.KeyEvent;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

public final class PointerSmoke {
    static final PointerSmoke game = new PointerSmoke();
    public PointerSmoke mouseHandler = this, keyboardHandler = this;
    private final List<String> events = new ArrayList<>();
    public static PointerSmoke getInstance() { return game; }
    public PointerSmoke getWindow() { return game; }
    public void execute(Runnable task) { task.run(); }
    public long handle() { return 77; }
    public int getScreenWidth() { return 960; }
    public int getScreenHeight() { return 540; }
    public boolean isMouseGrabbed() { return false; }
    public void onMove(long id, double x, double y, double dx, double dy) {
        if (id != 77 || x != 480 || y != 270) throw new AssertionError("cursor");
    }
    public static final class Button {
        final int code;
        public Button(int code, int mods) { this.code = code; }
    }
    public void onButton(long id, Button b, int action) { events.add("m"+b.code+":"+action); }
    public void onScroll(long id, double x, double y) { events.add("s"+x+":"+y); }
    public void textInput(long id, String text) { events.add(text); }
    public void keyPress(long id, int action, KeyEvent e) {
        events.add("k"+e.scan+":"+action+":"+e.mods);
    }
    public static void main(String[] args) throws Exception {
        AzaleaPointer p = new AzaleaPointer(PointerSmoke.class, Button.class);
        p.submit(.5,.5,-1,false,0);
        for (int b : new int[]{1,2}) p.submit(.5,.5,b,true,0);
        p.submit(0,-2,-6,false,0);
        for (int b : new int[]{2,1}) p.submit(.5,.5,b,false,0);
        p.submit(225,0,-2,true,1);
        p.submit(26,'w',-2,true,1);
        p.submit(26,'w',-2,false,1);
        p.submit(225,0,-2,false,0);
        p.submit(0x1f600,0,-5,false,0);
        p.submit(0x21b,0,-5,false,0);
        List<String> expected = Arrays.asList("m3:1","m2:1","s0.0:-2.0","m2:0","m3:0",
            "k225:1:1","k26:1:1","k26:0:1","k225:0:0","\ud83d\ude00","\u021b");
        if (!expected.equals(game.events)) throw new AssertionError(game.events);
        System.out.println("Passed client executor wheel, buttons, Shift+W and Unicode delivery");
    }
}
