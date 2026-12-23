import CoreGraphics
import Foundation
import Metal
import ZlyvaCore

/// Renders off screen at both display sizes and reports GPU time and memory growth.
func benchmark(settings: ZlyvaSettings, frames: Int) throws {
    guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
        throw UsageError(text: "Metal is not available")
    }
    var total = 0.0
    for (width, height) in [(5120, 2880), (3456, 2234)] {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: RainRenderer.outputFormat, width: width, height: height, mipmapped: false
        )
        descriptor.usage = .renderTarget
        descriptor.storageMode = .private
        guard let output = device.makeTexture(descriptor: descriptor) else { throw UsageError(text: "Out of GPU memory") }
        let renderer = try RainRenderer(device: device, atlas: .standard)
        var engine = RainEngine(size: CGSize(width: width, height: height), settings: settings, seed: 1, glyphCount: GlyphAtlas.standard.count)
        var gpu: [Double] = [], cpu: [Double] = []
        var settled = 0
        for frame in 0..<frames {
            try autoreleasepool {
                let start = Date.now
                engine.advance(by: 1.0 / 60)
                engine.elapsed = Double(frame) / 60
                guard let commands = queue.makeCommandBuffer() else { throw UsageError(text: "No command buffer") }
                renderer.encode(engine.instances, settings: settings, into: output, commands: commands)
                commands.commit()
                cpu.append(-start.timeIntervalSinceNow * 1000)
                commands.waitUntilCompleted()
                if let error = commands.error { throw error }
                gpu.append((commands.gpuEndTime - commands.gpuStartTime) * 1000)
            }
            if frame == frames / 10 { settled = memoryFootprint() }
        }
        let growth = Double(memoryFootprint() - settled) / 1_048_576
        let slow = percentile(gpu, 0.95)
        total += slow
        print(String(
            format: "%dx%d  GPU median %.2f ms, 95%% %.2f ms  CPU 95%% %.2f ms  memory growth %.1f MB",
            width, height, percentile(gpu, 0.5), slow, percentile(cpu, 0.95), growth
        ))
    }
    print(String(format: "Both displays, GPU 95%%: %.2f ms of 16.67 ms", total))
}

private func percentile(_ values: [Double], _ share: Double) -> Double {
    values.sorted()[min(values.count - 1, Int(Double(values.count) * share))]
}

private func memoryFootprint() -> Int {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
    let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
        }
    }
    return result == KERN_SUCCESS ? Int(info.phys_footprint) : 0
}
