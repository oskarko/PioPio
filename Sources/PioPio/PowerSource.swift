import Foundation
import IOKit.ps
import PioPioCore

/// Reads the internal battery through IOKit. Returns nil on Macs without a battery.
enum PowerSource {
    static func snapshot() -> PowerSnapshot? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }

        for source in list {
            guard let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue()
                    as? [String: Any],
                  description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType
            else { continue }
            let providing = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String?
            var level: Int?
            if let current = description[kIOPSCurrentCapacityKey] as? Int,
               let maximum = description[kIOPSMaxCapacityKey] as? Int, maximum > 0 {
                level = Int((Double(current) / Double(maximum) * 100).rounded())
            }
            return PowerSnapshot(onBattery: providing == kIOPMBatteryPowerKey, level: level)
        }
        return nil
    }
}
