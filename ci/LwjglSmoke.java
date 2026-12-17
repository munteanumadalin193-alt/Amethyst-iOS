import java.nio.IntBuffer;
import java.util.Collections;

public class LwjglSmoke {
    private static Class<?> check(String name) throws Exception {
        ClassLoader loader = LwjglSmoke.class.getClassLoader();
        String path = name.replace('.', '/') + ".class";
        if (Collections.list(loader.getResources(path)).size() != 1)
            throw new AssertionError("Missing or duplicate " + name);
        return Class.forName(name, false, loader);
    }

    public static void main(String[] args) throws Exception {
        check("org.lwjgl.system.MemoryUtil");
        check("org.lwjgl.glfw.CallbackBridge");
        check("org.lwjgl.glfw.GLFW").getMethod("glfwPlatformSupported", int.class);
        if (args[0].equals("341")) {
            check("org.lwjgl.util.spvc.Spvc").getMethod("spvc_get_version",
                IntBuffer.class, IntBuffer.class, IntBuffer.class);
            check("org.lwjgl.sdl.SDLPlatform").getMethod("SDL_GetPlatform");
            check("org.lwjgl.sdl.SDLInit");
            check("org.lwjgl.sdl.SDLVideo");
            check("org.lwjgl.util.shaderc.Shaderc");
            check("org.lwjgl.util.shaderc.SPV");
            check("org.lwjgl.util.vma.Vma");
            check("org.lwjgl.util.freetype.FreeType");
            check("org.lwjgl.openal.AL");
            check("org.lwjgl.opengl.GL");
            check("org.lwjgl.stb.STBImage");
        }
        System.out.println("Verified Java bindings for LWJGL " + args[0]);
    }
}
