package net.kdt.patchjna;

import java.io.*;
import java.lang.instrument.ClassFileTransformer;
import java.lang.instrument.IllegalClassFormatException;
import java.lang.instrument.Instrumentation;
import java.lang.reflect.InvocationTargetException;
import java.security.ProtectionDomain;

public class PatchJNAAgent implements ClassFileTransformer {
    public byte[] transform(ClassLoader loader, String className, Class<?> classBeingRedefined,
    ProtectionDomain protectionDomain, byte[] classfileBuffer) throws IllegalClassFormatException {
        byte[] transformeredByteCode = classfileBuffer;
        if ("com/mojang/blaze3d/platform/SDLEventHandler".equals(className) && Boolean.getBoolean("azalea.gameMouse")) {
            AzaleaPointer.start(loader);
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


    // Replace only the desktop menu operation with a valid empty void method.
    private static byte[] patchMacosMenu(byte[] original) throws IOException {
        DataInputStream in = new DataInputStream(new ByteArrayInputStream(original));
        ByteArrayOutputStream buffer = new ByteArrayOutputStream();
        DataOutputStream out = new DataOutputStream(buffer);
        out.writeInt(in.readInt());
        out.writeInt(in.readInt());
        int count = in.readUnsignedShort();
        out.writeShort(count);
        String[] utf = new String[count];
        for (int i = 1; i < count; i++) {
            int tag = in.readUnsignedByte();
            out.writeByte(tag);
            switch (tag) {
                case 1: utf[i] = in.readUTF(); out.writeUTF(utf[i]); break;
                case 3: case 4: case 9: case 10: case 11: case 12: case 17: case 18:
                    out.writeInt(in.readInt()); break;
                case 5: case 6: out.writeLong(in.readLong()); i++; break;
                case 7: case 8: case 16: case 19: case 20:
                    out.writeShort(in.readUnsignedShort()); break;
                case 15: out.writeByte(in.readUnsignedByte()); out.writeShort(in.readUnsignedShort()); break;
                default: throw new IOException("Unknown constant pool tag " + tag);
            }
        }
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
