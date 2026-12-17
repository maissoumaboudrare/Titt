import Foundation
func waitFor(_ message: String, _ condition: () -> Bool) {
  let end = Date().addingTimeInterval(5)
  while Date() < end && !condition() { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
  precondition(condition(), message)
  print("PTY OK ·", message)
}
var t = TerminalTranscript()
for part in ["\u{1B}[3", "1mrouge\u{1B}[0m", "\u{1B}]titre", "\u{7}✓"] { t.append(Array(part.utf8)[...]) }
precondition(t.text == "rouge✓")
t.append(Array(repeating: UInt8(65), count: 100_000)[...])
precondition(t.text.utf8.count == 48000)
let shell = Shell()
shell.cwd = FileManager.default.temporaryDirectory
func send(_ line: String) { shell.draft = line; shell.run() }
send("test -t 0 && test -t 1 && printf 'tty-%d\\n' 42")
waitFor("tty") { shell.text.contains("tty-42") }
send("cd / && value=142")
send("printf 'keep-%s-%d\\n' \"$PWD\" \"$value\"")
waitFor("session") { shell.text.contains("keep-/-142") }
send("read x && echo \"reply:$x\"")
send("café")
waitFor("stdin") { shell.text.contains("reply:café") }
send("printf 'ready-%d\\n' 19; sleep 40")
waitFor("running") { shell.text.contains("ready-19") }
shell.interrupt()
send("printf 'after-%d\\n' 9")
waitFor("interrupt") { shell.text.contains("after-9") }
shell.stop()
waitFor("stop") { !shell.running }
send("exit 7")
waitFor("restart") { !shell.running && shell.status.contains("7") }
