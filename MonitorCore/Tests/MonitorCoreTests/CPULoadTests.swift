import Testing
@testable import MonitorCore

@Suite struct CPULoadTests {
    @Test func loadIsShareOfBusyTicksBetweenSamples() {
        let a = CPUTicks(user: 100, system: 50, idle: 800, nice: 50)
        let b = CPUTicks(user: 130, system: 60, idle: 850, nice: 60)
        // delta: user 30, system 10, idle 50, nice 10 -> total 100
        let load = CPULoad(from: a, to: b)
        #expect(load.user == 0.4) // user + nice
        #expect(load.system == 0.1)
        #expect(load.total == 0.5)
    }

    @Test func noElapsedTicksMeansZeroLoad() {
        let a = CPUTicks(user: 1, system: 1, idle: 1, nice: 0)
        #expect(CPULoad(from: a, to: a).total == 0)
    }

    @Test func counterGoingBackwardsMeansZeroLoadNotACrash() {
        let a = CPUTicks(user: 100, system: 100, idle: 100, nice: 0)
        let b = CPUTicks(user: 10, system: 10, idle: 10, nice: 0)
        #expect(CPULoad(from: a, to: b).total == 0)
    }
}
