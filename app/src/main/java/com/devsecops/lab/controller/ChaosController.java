package com.devsecops.lab.controller;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * Controlled chaos endpoint for Week 11 SRE OOMKilled drills.
 * Disabled by default; only enabled when APP_DEBUG_CHAOS_ENABLED=true.
 */
@RestController
@RequestMapping("/debug")
@ConditionalOnProperty(name = "app.debug.chaos-enabled", havingValue = "true")
public class ChaosController {

    private final List<byte[]> allocatedBlocks = new ArrayList<>();

    @PostMapping("/alloc")
    public Map<String, Object> allocateMemory(@RequestParam(defaultValue = "32") int mb) {
        int safeMb = Math.min(Math.max(mb, 1), 256);
        allocatedBlocks.add(new byte[safeMb * 1024 * 1024]);
        long totalMb = allocatedBlocks.stream().mapToLong(b -> b.length / (1024L * 1024L)).sum();
        return Map.of("allocatedMb", safeMb, "totalHeldMb", totalMb);
    }

    @DeleteMapping("/alloc")
    public Map<String, String> clearMemory() {
        allocatedBlocks.clear();
        return Map.of("status", "cleared");
    }
}
