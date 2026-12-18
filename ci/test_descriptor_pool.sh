#!/bin/bash
# Execute the packaged agent with a small RenderPearl-shaped fixture. No GPU or game download.
set -euo pipefail
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cat > "$work/MemoryStack.java" <<'JAVA'
package org.lwjgl.system;
public final class MemoryStack {}
JAVA
cat > "$work/VkDescriptorPoolSize.java" <<'JAVA'
package org.lwjgl.vulkan;
import org.lwjgl.system.MemoryStack;
public final class VkDescriptorPoolSize {
    public static final class Buffer {
        public final int[] types, counts;
        Buffer(int size) { types = new int[size]; counts = new int[size]; }
        public long address(int index) { return index; }
    }
    private static Buffer active;
    public static Buffer calloc(int size, MemoryStack stack) {
        return active = new Buffer(size);
    }
    public static void ntype(long pointer, int type) { active.types[(int)pointer] = type; }
    public static void ndescriptorCount(long pointer, int count) { active.counts[(int)pointer] = count; }
}
JAVA
cat > "$work/DescriptorPool.java" <<'JAVA'
package com.mojang.renderpearl.backend.vulkan;
import org.lwjgl.vulkan.VkDescriptorPoolSize;
import org.lwjgl.system.MemoryStack;
import java.util.Arrays;
public final class DescriptorPool {
    public static void main(String[] args) {
        MemoryStack stack = new MemoryStack();
        boolean enabled = Boolean.getBoolean("azalea.oitPool");
        VkDescriptorPoolSize.Buffer sizes = VkDescriptorPoolSize.calloc(3, stack);
        int[] types = enabled ? new int[]{0,0,0,10} : new int[3];
        int[] counts = enabled ? new int[]{0,0,0,1024} : new int[3];
        if (!Arrays.equals(sizes.types, types) || !Arrays.equals(sizes.counts, counts))
            throw new AssertionError("Incorrect attachment budget or existing slots changed");
        if (VkDescriptorPoolSize.calloc(4, stack).types.length != 4)
            throw new AssertionError("Unexpected change to an expanded pool");
        if (OtherPool.allocate(stack).types.length != 3)
            throw new AssertionError("Unrelated allocator changed");
    }
}
class OtherPool {
    static VkDescriptorPoolSize.Buffer allocate(MemoryStack stack) {
        return VkDescriptorPoolSize.calloc(3, stack);
    }
}
JAVA
"$JAVA_HOME/bin/javac" -d "$work" "$work"/*.java
for enabled in true false; do
    "$JAVA_HOME/bin/java" -Xverify:all "-javaagent:$1" "-Dazalea.oitPool=$enabled" \
        -cp "$work" com.mojang.renderpearl.backend.vulkan.DescriptorPool
done
