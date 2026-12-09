/// Reads one kind of raw value from the system. Samplers are not thread-safe;
/// the scheduler calls each one from its own serial background queue.
/// `sample()` returns nil when no value is available yet (delta samplers on their
/// first call) or the source is unavailable on this machine.
public protocol Sampler: AnyObject {
    associatedtype Value: Sendable
    func sample() -> Value?
}
