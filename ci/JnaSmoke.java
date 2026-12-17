import java.io.File;
import com.sun.jna.Native;
import com.sun.jna.NativeLibrary;

public class JnaSmoke {
    public static void main(String[] args) throws Exception {
        if (Native.POINTER_SIZE != 8) throw new AssertionError("Expected 64-bit runtime");
        File expected = new File(args[0]).getCanonicalFile();
        File loaded = new File(System.getProperty("jnidispatch.path")).getCanonicalFile();
        if (!expected.equals(loaded)) throw new AssertionError("Unexpected dispatcher: " + loaded);
        int pid = NativeLibrary.getProcess().getFunction("getpid").invokeInt(new Object[0]);
        if (pid <= 0) throw new AssertionError("JNA native call failed");
        System.out.println("JNA bootstrap and native call passed on macOS using " + loaded);
    }
}
