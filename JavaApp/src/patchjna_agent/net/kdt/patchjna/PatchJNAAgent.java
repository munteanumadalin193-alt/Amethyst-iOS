package net.kdt.patchjna;

import java.io.*;
import java.lang.instrument.ClassFileTransformer;
import java.lang.instrument.IllegalClassFormatException;
import java.lang.instrument.Instrumentation;
import java.nio.ByteBuffer;
import java.security.ProtectionDomain;

public class PatchJNAAgent implements ClassFileTransformer {
    public byte[] transform(ClassLoader loader, String className, Class<?> classBeingRedefined,
    ProtectionDomain protectionDomain, byte[] classfileBuffer) throws IllegalClassFormatException {
        byte[] transformeredByteCode = classfileBuffer;
        if ("com/mojang/blaze3d/platform/SDLEventHandler".equals(className) && Boolean.getBoolean("azalea.gameMouse")) {
            AzaleaPointer.start(loader);
        }
        if ("com/mojang/renderpearl/backend/vulkan/DescriptorPool".equals(className)
                && Boolean.getBoolean("azalea.oitPool")) {
            try {
                return patchDescriptorPool(classfileBuffer);
            } catch (IOException | RuntimeException e) {
                System.err.println("PatchJNAAgent: OIT pool unchanged, disable Improved Transparency: " + e);
            }
        }
        if ("com/mojang/blaze3d/platform/MacosUtil".equals(className)) {
            try {
                return patchMacosMenu(classfileBuffer);
            } catch (IOException e) {
                System.err.println("PatchJNAAgent: macOS menu patch failed: " + e);
            }
        }
        if ("com/sun/jna/Platform".equals(className)) {
            System.out.println("PatchJNAAgent: Replacing class");
            try {
                InputStream inputStream = PatchJNAAgent.class.getClassLoader().getResourceAsStream("com/sun/jna/Platform.class.patch");
                transformeredByteCode = new byte[inputStream.available()];
                DataInputStream dataInputStream = new DataInputStream(inputStream);
                dataInputStream.readFully(transformeredByteCode);
            } catch (Exception e) {
                e.printStackTrace();
            }
        }
        return transformeredByteCode;
    }


    // Keep the original constants byte-for-byte. Record offsets when a method reference
    // needs to be resolved, including forward references and double-slot entries.
    private static String[] readConstants(DataInputStream in, int size, int count, int[] offsets) throws IOException {
        String[] utf = new String[count];
        for (int i = 1; i < count; i++) {
            if (offsets != null) offsets[i] = size - in.available();
            int tag = in.readUnsignedByte();
            switch (tag) {
                case 1: utf[i] = in.readUTF(); break;
                case 3: case 4: case 9: case 10: case 11: case 12: case 17: case 18:
                    in.readInt(); break;
                case 5: case 6: in.readLong(); i++; break;
                case 7: case 8: case 16: case 19: case 20:
                    in.readUnsignedShort(); break;
                case 15: in.readUnsignedByte(); in.readUnsignedShort(); break;
                default: throw new IOException("Unknown constant pool tag " + tag);
            }
        }
        return utf;
    }

    // Redirect only the static pool-size allocator. Keeping the descriptor and
    // instruction lengths identical preserves stack maps and Fabric transformations.
    private static byte[] patchDescriptorPool(byte[] original) throws IOException {
        DataInputStream in = new DataInputStream(new ByteArrayInputStream(original));
        in.readLong(); // magic and class version
        int count = in.readUnsignedShort();
        if (count > 65533) throw new IOException("Constant pool full");
        int[] offsets = new int[count];
        String[] utf = readConstants(in, original.length, count, offsets);
        ByteBuffer data = ByteBuffer.wrap(original);
        int ref = -1;
        for (int i = 1; i < count; i++) {
            int pos = offsets[i];
            if (pos == 0 || data.get(pos) != 10) continue; // CONSTANT_Methodref
            int owner = offsets[data.getChar(pos + 1)];
            int signature = offsets[data.getChar(pos + 3)];
            if ("org/lwjgl/vulkan/VkDescriptorPoolSize".equals(utf[data.getChar(owner + 1)])
                    && "calloc".equals(utf[data.getChar(signature + 1)])
                    && "(ILorg/lwjgl/system/MemoryStack;)Lorg/lwjgl/vulkan/VkDescriptorPoolSize$Buffer;"
                        .equals(utf[data.getChar(signature + 3)])) {
                if (ref != -1) throw new IOException("Ambiguous pool allocator");
                ref = pos;
            }
        }
        if (ref == -1) throw new IOException("Pool allocator not found");
        ByteArrayOutputStream buffer = new ByteArrayOutputStream(original.length + 64);
        DataOutputStream out = new DataOutputStream(buffer);
        int end = original.length - in.available();
        out.write(original, 0, 8);
        out.writeShort(count + 2);
        out.write(original, 10, ref + 1 - 10);
        out.writeShort(count); // point the Methodref at our new CONSTANT_Class
        out.write(original, ref + 3, end - (ref + 3));
        out.writeByte(7);
        out.writeShort(count + 1);
        out.writeByte(1);
        out.writeUTF("net/kdt/patchjna/AzaleaDescriptorPool");
        out.write(original, end, in.available());
        System.out.println("PatchJNAAgent: installed 26.4 Vulkan OIT pool fix");
        return buffer.toByteArray();
    }

    // Replace only the desktop menu operation with a valid empty void method.
    private static byte[] patchMacosMenu(byte[] original) throws IOException {
        DataInputStream in = new DataInputStream(new ByteArrayInputStream(original));
        ByteArrayOutputStream buffer = new ByteArrayOutputStream();
        DataOutputStream out = new DataOutputStream(buffer);
        in.readLong();
        int count = in.readUnsignedShort();
        String[] utf = readConstants(in, original.length, count, null);
        out.write(original, 0, original.length - in.available());
        for (int i = 0; i < 3; i++) out.writeShort(in.readUnsignedShort());
        int interfaces = in.readUnsignedShort();
        out.writeShort(interfaces);
        for (int i = 0; i < interfaces; i++) out.writeShort(in.readUnsignedShort());
        boolean patched = false;
        for (int group = 0; group < 2; group++) {
            int members = in.readUnsignedShort();
            out.writeShort(members);
            for (int i = 0; i < members; i++) {
                int access = in.readUnsignedShort(), name = in.readUnsignedShort(), desc = in.readUnsignedShort();
                out.writeShort(access); out.writeShort(name); out.writeShort(desc);
                int attrs = in.readUnsignedShort();
                out.writeShort(attrs);
                for (int a = 0; a < attrs; a++) {
                    int attr = in.readUnsignedShort(), length = in.readInt();
                    byte[] data = new byte[length];
                    in.readFully(data);
                    out.writeShort(attr);
                    if (group == 1 && "disableCloseWindowMenuItem".equals(utf[name])
                            && utf[desc].endsWith(")V") && "Code".equals(utf[attr])) {
                        out.writeInt(13);
                        out.writeShort(0);
                        out.writeShort(((data[2] & 255) << 8) | (data[3] & 255));
                        out.writeInt(1);
                        out.writeByte(0xb1);
                        out.writeShort(0);
                        out.writeShort(0);
                        patched = true;
                    } else {
                        out.writeInt(length); out.write(data);
                    }
                }
            }
        }
        byte[] tail = new byte[in.available()];
        in.readFully(tail);
        out.write(tail);
        if (!patched) throw new IOException("MacosUtil menu method not found");
        System.out.println("PatchJNAAgent: disabled macOS window menu operation on iOS");
        return buffer.toByteArray();
    }

    public static void premain(String args, Instrumentation instrumentation) {
        System.out.println("PatchJNAAgent: premain called");
        instrumentation.addTransformer(new PatchJNAAgent());
    }
}
