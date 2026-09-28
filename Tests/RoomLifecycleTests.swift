// Run: swiftc Fastboard/Classes/Public/FastRoom/RoomLifecycle.swift Tests/RoomLifecycleTests.swift -o /tmp/fastboard-lifecycle-tests && /tmp/fastboard-lifecycle-tests
@main struct RoomLifecycleTests {
    static func main() {
        let gate = RoomLifecycle()
        assert(gate.beginJoin())
        let generation = gate.generation
        gate.beginLeave()
        assert(generation != gate.generation)
        assert(!gate.beginJoin())
        assert(!gate.joined())
        assert(!gate.beginJoin())
        gate.left()
        assert(gate.beginJoin())
        assert(gate.joined())
        gate.beginLeave()
        gate.left(success: false)
        assert(!gate.beginJoin())

        let failedJoin = RoomLifecycle()
        assert(failedJoin.beginJoin())
        failedJoin.beginLeave()
        failedJoin.joinFailed()
        assert(failedJoin.beginJoin())
        failedJoin.fail()
        failedJoin.joinFailed()
        assert(!failedJoin.beginJoin())
        failedJoin.destroy()
        assert(!failedJoin.joined())
        failedJoin.left()
        failedJoin.fail()
        assert(failedJoin.state == .destroyed)

        var results: [Bool] = []
        var completion: RoomCompletion<Bool>!
        completion = RoomCompletion { value in
            results.append(value)
            completion.call(true) // reentrancy must not call again
        }
        completion.call(false)
        completion.call(true)
        assert(results == [false])
        print("PASS: cancelled join, cleanup ordering, failed cleanup, setup failure, destroy, exactly-once reentrancy")
    }
}
