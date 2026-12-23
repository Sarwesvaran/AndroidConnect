import Foundation
final class EventLog: @unchecked Sendable {
    private let lock = NSLock()
    private var events: [TransferEvent] = []
    func add(_ event: TransferEvent) { lock.lock(); defer { lock.unlock() }; events.append(event) }
    func snapshot() -> [TransferEvent] { lock.lock(); defer { lock.unlock() }; return events }
}
@main struct Test {
 static func main() async throws {
  let m = MTP(helper: URL(fileURLWithPath:CommandLine.arguments[1]))
  let p = try await m.info(); let s = p.stores[0].id
  precondition(p.usbSpeed == 3 && p.linkDescription.contains("480 Mb/s"))
  let log = EventLog()
  let observer: TransferObserver = { log.add($0) }
  let start = TransferEvent(id:"test",name:"large.bin",label:"USB",bytes:0,total:1000,state:.start)
  var meter = TransferMeter(start,now:10)
  meter.update(TransferEvent(id:"test",name:"large.bin",label:"USB",bytes:250,total:1000,state:.progress),now:11)
  precondition(meter.fraction == 0.25 && meter.liveSpeed(now:11) == 250 && meter.eta(now:11) == 3)
  precondition(meter.liveSpeed(now:15) == nil && meter.eta(now:15) == nil)
  meter.update(TransferEvent(id:"test",name:"large.bin",label:"USB",bytes:1000,total:1000,state:.progress),now:14)
  precondition(meter.fraction == 0.99)
  meter.update(TransferEvent(id:"test",name:"large.bin",label:"USB",bytes:1000,total:1000,state:.completed),now:15)
  precondition(meter.fraction == 1 && !meter.active && meter.averageSpeed == 200)
  let partial = TransferEvent(id:"failed",name:"large.bin",label:"USB",bytes:30,total:100,state:.progress)
  var interrupted = TransferMeter(partial)
  interrupted.fail(); precondition(interrupted.event.state == .failed && interrupted.fraction == 0.3)

  let root = try await m.list(s, MTP.root); precondition(root.first?.name == "Download")
  let contents = try await m.list(s, root[0].id); precondition(contents.first?.name == "hello.txt")
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:false)
  defer {try? FileManager.default.removeItem(at:dir)}
  try await m.download(contents[0], store:s, to:dir, observer:observer)
  let received = log.snapshot()
  precondition(received.first?.state == .start && received.last?.state == .completed)
  precondition(received.last?.bytes == 5 && received.contains(where: {$0.state == .progress && $0.bytes == 2}))
  let text = try String(contentsOf:dir.appendingPathComponent("hello.txt")); precondition(text == "hello")
  let src = dir.appendingPathComponent("upload \t Unicode é.txt"); try Data("test".utf8).write(to:src)
  try await m.upload(src,store:s,parent:3,observer:observer)
  let sent = log.snapshot()
  precondition(sent.last?.state == .completed && sent.last?.bytes == 4)
  precondition(sent.last?.name == src.lastPathComponent)
  do { try await m.upload(src,store:s,parent:3,observer:observer); fatalError("expected collision") } catch { precondition(log.snapshot().last?.state == .failed) }
  // A helper error closes the MTP session. Reopen before testing copy/move.
  _ = try await m.info()
  // Corrupt destination must never cause removal of source.
  do { try await m.copy(contents[0],from:s,parent:3,to:s,parent:6,move:true); fatalError("expected verification failure") } catch { print("Expected corrupt-copy failure:",error.localizedDescription) }
  let original = try await m.list(s,3); precondition(original.contains(contents[0]))
  try await m.copy(contents[0],from:s,parent:3,to:s,parent:5,move:false)
  let copied = try await m.list(s,5); precondition(copied.first?.name == "hello.txt")
  do { try await m.copy(contents[0],from:s,parent:3,to:s,parent:5,move:true); fatalError("expected collision") } catch { print("Expected collision:",error.localizedDescription) }
  let afterCollision = try await m.list(s,3); precondition(afterCollision.contains(contents[0]))
  try await m.delete(copied[0],store:s,parent:5)
  let deleted = try await m.list(s,5); precondition(deleted.isEmpty)
  try await m.copy(contents[0],from:s,parent:3,to:s,parent:5,move:true)
  let afterMove = try await m.list(s,3); precondition(!afterMove.contains(contents[0]))
  let moved = try await m.list(s,5); precondition(moved.first?.name == "hello.txt")
  do { try await m.delete(contents[0],store:s,parent:3); fatalError("expected stale ID failure") } catch { print("Expected stale delete failure:",error.localizedDescription) }
  _ = try await m.info()
  do { _ = try await m.list(s,999); fatalError("expected error") } catch { print("Expected failure:",error.localizedDescription) }
  let connected = await m.isConnected(); precondition(!connected)
  _ = try await m.info(); await m.disconnect()
  print("Swift persistent session mock test passed")
 }
}
