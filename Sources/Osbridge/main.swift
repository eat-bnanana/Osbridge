import Foundation

if CommandLine.arguments.contains("--self-test") {
    final class ResultBox: @unchecked Sendable {
        var passed = false
    }
    let box = ResultBox()
    let semaphore = DispatchSemaphore(value: 0)
    DispatchQueue.global(qos: .userInitiated).async {
        Task {
            box.passed = await SelfTest.run()
            semaphore.signal()
        }
    }
    if semaphore.wait(timeout: .now() + 20) == .timedOut {
        fputs("SELF-TEST FAIL timeout\n", stderr)
        exit(1)
    }
    exit(box.passed ? 0 : 1)
}

OsbridgeApp.main()
