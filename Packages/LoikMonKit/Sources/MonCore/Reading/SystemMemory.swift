import Foundation

/// The memory of this Mac.
public enum SystemMemory {
    public static var total: Int { Int(ProcessInfo.processInfo.physicalMemory) }
    /// With 8 GB, the model is not kept open when nothing is read.
    public static var isSmall: Bool { total < 12 << 30 }

    /// Bytes that were moved to the disk because the memory was full.
    static var swap: Int {
        #if canImport(Darwin)
            var usage = xsw_usage(), size = MemoryLayout<xsw_usage>.size
            return sysctlbyname("vm.swapusage", &usage, &size, nil, 0) == 0 ? Int(usage.xsu_used) : 0
        #else
            return 0
        #endif
    }
}
