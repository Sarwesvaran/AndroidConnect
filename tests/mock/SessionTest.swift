import Foundation
@main struct Test {
 static func main() async throws {
  let m = MTP(helper: URL(fileURLWithPath:CommandLine.arguments[1]))
  let p = try await m.info(); let s = p.stores[0].id
  let root = try await m.list(s, MTP.root); precondition(root.first?.name == "Download")
  let contents = try await m.list(s, root[0].id); precondition(contents.first?.name == "hello.txt")
  let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:false)
  defer {try? FileManager.default.removeItem(at:dir)}
  try await m.download(contents[0], store:s, to:dir)
  let text = try String(contentsOf:dir.appendingPathComponent("hello.txt")); precondition(text == "hello")
  let src = dir.appendingPathComponent("upload \t Unicode é.txt"); try Data("test".utf8).write(to:src)
  try await m.upload(src,store:s,parent:3)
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
