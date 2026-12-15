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
  do { _ = try await m.list(s,999); fatalError("expected error") } catch { print("Expected failure:",error.localizedDescription) }
  let connected = await m.isConnected(); precondition(!connected)
  _ = try await m.info(); await m.disconnect()
  print("Swift persistent session mock test passed")
 }
}
