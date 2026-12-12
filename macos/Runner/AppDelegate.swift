import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  // Cmd+Q doesn't quit straight away: it asks Hopper Board, which wants the
  // staff PIN first. Board quits itself once the PIN is right.
  override func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    if let window = mainFlutterWindow {
      window.performClose(nil)
      return .terminateCancel
    }
    return .terminateNow
  }
}
