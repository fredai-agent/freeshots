import AppKit
import Testing
import FreeshotsCore
@testable import Freeshots

@MainActor private final class CaptureStub: ScreenCapturing {
    var result: CaptureResult?
    var failure = false
    var ready = true
    var requests: [CaptureRequest] = []
    var hold: CheckedContinuation<Void,Never>?
    var shouldHold = false
    func availability(of target: CaptureTarget) async throws -> RecaptureAvailability { ready ? .ready:.unavailable }
    func capture(_ request: CaptureRequest) async throws -> CaptureResult? {
        requests.append(request)
        if shouldHold { await withCheckedContinuation { hold = $0 } }
        if failure { throw ScreenCaptureService.Failure.commandFailed }
        return result
    }
}

@MainActor private func coordinatorFixture(_ backend: CaptureStub, confirm: @escaping () async -> Bool = { true }, hide: @escaping () -> Void = {}) -> CaptureCoordinator {
    let defaults = UserDefaults(suiteName:"Freeshots-test-\(UUID())")!
    defaults.set(false,forKey:"rememberLastScreenshot")
    return CaptureCoordinator(captureService:backend,preferences:defaults,confirmDiscard:confirm,hideEditor:hide,showEditor:{})
}
@MainActor private func areaResult() -> CaptureResult {
    .init(image:NSImage(size:NSSize(width:20,height:20)),name:"Area",target:.area(.init(rect:CGRect(x:0,y:0,width:20,height:20),displays:[])))
}

@MainActor @Test func failedCapturePreservesEditorAndTargets() async {
    let backend = CaptureStub(); backend.result = areaResult()
    let coordinator = coordinatorFixture(backend)
    await coordinator.perform(.captureArea)
    let original = coordinator.screenshot, target = coordinator.recaptureSession.target(for:.area)
    coordinator.markup.add(.init(tool:.arrow,start:.zero,end:CGPoint(x:1,y:1)))
    let marks = coordinator.markup.annotations
    backend.failure = true
    await coordinator.perform(.recaptureArea)
    #expect(coordinator.screenshot === original)
    #expect(coordinator.markup.annotations == marks)
    #expect(coordinator.recaptureSession.target(for:.area) == target)
    #expect(!coordinator.isCapturing)
}

@MainActor @Test func discardCancellationDoesNotHideEditor() async {
    let backend = CaptureStub(); backend.result = areaResult()
    var hidden = false
    let coordinator = coordinatorFixture(backend,confirm:{false},hide:{hidden = true})
    coordinator.screenshot = NSImage(size:NSSize(width:10,height:10))
    coordinator.markup.add(.init(tool:.arrow,start:.zero,end:CGPoint(x:1,y:1)))
    await coordinator.perform(.captureArea)
    #expect(!hidden && backend.requests.isEmpty && coordinator.markup.annotations.count == 1)
}

@MainActor @Test func onlySuccessfulMatchingCaptureChangesTarget() async {
    let backend = CaptureStub(); backend.result = areaResult()
    let coordinator = coordinatorFixture(backend)
    await coordinator.perform(.captureArea)
    let area = coordinator.recaptureSession.target(for:.area)
    backend.result = .init(image:NSImage(size:NSSize(width:30,height:30)),name:"Screen",target:.screen(displayUUID:"a"))
    await coordinator.perform(.captureDisplay)
    #expect(coordinator.recaptureSession.target(for:.area) == area)
    #expect(coordinator.recaptureSession.target(for:.display) == .screen(displayUUID:"a"))
    backend.result = nil
    await coordinator.perform(.captureWindow)
    #expect(coordinator.recaptureSession.target(for:.window) == nil)
}

@MainActor @Test func lateAndDuplicateCaptureCannotOverwrite() async {
    let backend = CaptureStub(); backend.result = areaResult(); backend.shouldHold = true
    let coordinator = coordinatorFixture(backend)
    let first = Task { await coordinator.perform(.captureArea) }
    for _ in 0..<100 { if backend.hold != nil { break }; await Task.yield() }
    await coordinator.perform(.captureWindow)
    backend.hold?.resume(); backend.hold = nil
    await first.value
    #expect(backend.requests.count == 1)
    #expect(coordinator.screenshotName == "Area")
}

@MainActor @Test func revalidationHandlesLossAndRecovery() async {
    let backend = CaptureStub(); backend.result = areaResult()
    let coordinator = coordinatorFixture(backend)
    await coordinator.perform(.captureArea)
    backend.ready = false
    await coordinator.perform(.recaptureArea)
    #expect(coordinator.statusMessage == "The previous area is unavailable. Use Capture Area to select it again.")
    #expect(backend.requests.count == 1)
    backend.ready = true
    await coordinator.perform(.recaptureArea)
    #expect(backend.requests.count == 2)
}

@MainActor @Test func timedCaptureUsesOneFiveSecondDelay() async {
    let backend = CaptureStub(); backend.result = areaResult()
    let coordinator = coordinatorFixture(backend)
    await coordinator.perform(.captureArea,timed:true)
    await coordinator.perform(.recaptureArea,timed:true)
    #expect(backend.requests.map(\.delaySeconds) == [5,0])
}
