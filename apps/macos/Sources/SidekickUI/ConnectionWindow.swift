import AppKit
import SidekickCore
import SwiftUI

/// Construction and background updates never focus this window. Only showFromUserAction does.
@MainActor
public final class ConnectionWindow: NSObject, NSWindowDelegate {
  public let window: NSWindow
  private let controller: CompanionController
  public init(controller: CompanionController) {
    self.controller = controller
    window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 540, height: 620),
      styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
    super.init()
    window.title = "Sidekick · 프로젝트 및 연결"
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: ConnectionSettings(controller: controller))
    window.delegate = self
    window.center()
  }
  public func showFromUserAction() {
    window.contentView = NSHostingView(rootView: ConnectionSettings(controller: controller))
    NSApplication.shared.activate(ignoringOtherApps: true)
    window.makeKeyAndOrderFront(nil)
    Task { await controller.loadConnections() }
  }
  public func windowWillClose(_ notification: Notification) {
    controller.discardCredential()
    window.contentView = nil
  }
  public func close() {
    controller.discardCredential()
    window.close()
  }
}

private struct ConnectionSettings: View {
  @ObservedObject var controller: CompanionController
  @State private var revealToken = false
  @State private var copied = false

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 16) {
        Text(controller.statusText).font(.headline)
        if controller.availability == .failed {
          Button("로컬 연결 다시 시작") { Task { await controller.start() } }
        }
        if !controller.projects.isEmpty {
          Text("표시 프로젝트").font(.headline)
          ForEach(controller.projects) { project in
            Button {
              controller.selectProject(project.id)
            } label: {
              HStack {
                Image(
                  systemName: controller.selectedProjectID == project.id
                    ? "checkmark.circle.fill" : "circle")
                VStack(alignment: .leading) {
                  Text("\(project.name) · \(project.id.uuidString.prefix(8))")
                  Text(project.statusText).font(.caption)
                }
                Spacer()
                if !project.failedRunIDs.isEmpty { Text("미확인 실패 \(project.failedRunIDs.count)") }
              }
            }.buttonStyle(.plain)
          }
          if let project = controller.selectedProject {
            ForEach(project.runs, id: \.runID) { run in
              HStack {
                VStack(alignment: .leading) {
                  Text(run.displayName)
                  Text("\(run.status.rawValue) · \(run.runID.uuidString.prefix(8))").font(.caption)
                }
                Spacer()
                if project.failedRunIDs.contains(run.runID) {
                  Button("실패 확인") { controller.acknowledgeFailure(run.runID) }
                }
              }
            }
          }
        }
        Divider()
        Text("IDEA 연결").font(.headline)
        Text("새 토큰을 IDEA 플러그인 설정에 붙여 넣으세요. 기존 토큰은 다시 표시하지 않습니다.")
          .font(.caption)
        Button("새 연결 토큰 생성") { Task { await controller.createConnection() } }
          .disabled(controller.credentialBusy || controller.availability != .running)
        if let credential = controller.newCredential {
          Text("이 창을 닫으면 토큰 표시가 사라집니다.").font(.caption)
          if revealToken {
            Text(credential.token).font(.system(.caption, design: .monospaced)).textSelection(
              .enabled)
          } else {
            SecureField("새 토큰", text: .constant(credential.token)).textFieldStyle(.roundedBorder)
          }
          HStack {
            Button(revealToken ? "토큰 숨기기" : "토큰 표시") { revealToken.toggle() }
            Button(copied ? "복사됨" : "토큰 복사") {
              NSPasteboard.general.clearContents()
              NSPasteboard.general.setString(credential.token, forType: .string)
              copied = true
            }
          }
        }
        if let error = controller.connectionError { Text(error).foregroundStyle(.red) }
        ForEach(controller.connections) { connection in
          HStack {
            VStack(alignment: .leading) {
              Text(connection.connectorID.uuidString).font(.system(.caption, design: .monospaced))
              Text(connection.createdAt, format: .dateTime).font(.caption)
            }
            Spacer()
            Button("연결 폐기", role: .destructive) {
              Task { await controller.revokeConnection(connection.connectorID) }
            }.disabled(controller.credentialBusy)
          }
        }
      }.padding(20)
    }
    .onChange(of: controller.newCredential?.connectorID) { _, _ in
      revealToken = false
      copied = false
    }
  }
}
