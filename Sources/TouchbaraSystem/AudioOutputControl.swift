import CoreAudio
import Foundation

/// Output volume and mute of the default output device, through CoreAudio. The volume is the device's virtual main
/// volume, which also exists on devices without a hardware volume. A property the device does not have reads as nil,
/// so its control is shown disabled, and writing to it throws `unsupported`.
public enum AudioOutputControl {
    /// AudioHardwareService's virtual main volume selector ('vmvc').
    static let virtualMainVolumeSelector: AudioObjectPropertySelector = 0x766D_7663

    /// The output volume from 0 to 1, or nil when there is no output device or it has no volume property.
    public static func volume() throws -> Double? {
        guard let device = try defaultOutputDevice() else { return nil }
        let value = try read(Float32(0), from: device, address: outputAddress(virtualMainVolumeSelector))
        return value.map { Double($0) }
    }

    /// Sets the output volume, clamped to 0 to 1.
    public static func setVolume(_ level: Double) throws {
        let device = try requireOutputDevice()
        let value = Float32(min(max(level, 0), 1))
        guard try write(value, to: device, address: outputAddress(virtualMainVolumeSelector)) else {
            throw SystemError.unsupported("Output volume")
        }
    }

    /// Whether the output is muted, or nil when there is no output device or it has no mute property.
    public static func isMuted() throws -> Bool? {
        guard let device = try defaultOutputDevice() else { return nil }
        let value = try read(UInt32(0), from: device, address: outputAddress(kAudioDevicePropertyMute))
        return value.map { $0 != 0 }
    }

    /// Mutes or unmutes the output.
    public static func setMuted(_ muted: Bool) throws {
        let device = try requireOutputDevice()
        let value: UInt32 = muted ? 1 : 0
        guard try write(value, to: device, address: outputAddress(kAudioDevicePropertyMute)) else {
            throw SystemError.unsupported("Mute")
        }
    }

    /// The default output device, or nil when the system has none.
    static func defaultOutputDevice() throws -> AudioObjectID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        var device = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &device)
        guard status == noErr else { throw SystemError.failed("Reading the default output device") }
        return device == AudioObjectID(kAudioObjectUnknown) ? nil : device
    }

    private static func requireOutputDevice() throws -> AudioObjectID {
        guard let device = try defaultOutputDevice() else { throw SystemError.unsupported("Output device") }
        return device
    }

    private static func outputAddress(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain)
    }

    /// Reads a property. Nil when the device does not have it.
    private static func read<Value>(
        _ initial: Value, from device: AudioObjectID, address: AudioObjectPropertyAddress
    ) throws -> Value? {
        var address = address
        guard AudioObjectHasProperty(device, &address) else { return nil }
        var value = initial
        var size = UInt32(MemoryLayout<Value>.size)
        let status = withUnsafeMutableBytes(of: &value) { buffer in
            AudioObjectGetPropertyData(device, &address, 0, nil, &size, buffer.baseAddress!)
        }
        guard status == noErr else { throw SystemError.failed("Reading an audio property") }
        return value
    }

    /// Writes a property. Returns false when the device does not have it.
    private static func write<Value>(
        _ value: Value, to device: AudioObjectID, address: AudioObjectPropertyAddress
    ) throws -> Bool {
        var address = address
        guard AudioObjectHasProperty(device, &address) else { return false }
        let size = UInt32(MemoryLayout<Value>.size)
        let status = withUnsafeBytes(of: value) { buffer in
            AudioObjectSetPropertyData(device, &address, 0, nil, size, buffer.baseAddress!)
        }
        guard status == noErr else { throw SystemError.failed("Setting an audio property") }
        return true
    }
}
