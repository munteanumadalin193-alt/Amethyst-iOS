package net.kdt.patchjna;

import org.lwjgl.system.MemoryStack;
import org.lwjgl.vulkan.VkDescriptorPoolSize;

import static org.lwjgl.vulkan.VK10.VK_DESCRIPTOR_TYPE_INPUT_ATTACHMENT;

/** Called only when RenderPearl creates a descriptor pool on Minecraft 26.4. */
public final class AzaleaDescriptorPool {
    private AzaleaDescriptorPool() {}

    public static VkDescriptorPoolSize.Buffer calloc(int count, MemoryStack stack) {
        // RenderPearl fills slots 0..2 with uniform buffers, combined image samplers
        // and uniform texel buffers. MoltenVK also needs a budget for subpass inputs.
        if (count != 3) return VkDescriptorPoolSize.calloc(count, stack);
        VkDescriptorPoolSize.Buffer sizes = VkDescriptorPoolSize.calloc(count + 1, stack);
        // Reuse the caller's stack frame and leave the buffer position at zero.
        long entry = sizes.address(count);
        VkDescriptorPoolSize.ntype(entry, VK_DESCRIPTOR_TYPE_INPUT_ATTACHMENT);
        VkDescriptorPoolSize.ndescriptorCount(entry, 1024); // matches the pool's maxSets
        return sizes;
    }
}
