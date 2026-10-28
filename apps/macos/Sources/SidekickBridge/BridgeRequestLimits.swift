import Foundation
import NIOCore

struct BridgeRequestLimits: Sendable {
  let maximumConnections: Int
  let maximumConcurrentWork: Int
  let headerTimeout: TimeAmount
  let bodyTimeout: TimeAmount
  let overallTimeout: TimeAmount

  init(
    maximumConnections: Int = 32, maximumConcurrentWork: Int = 32,
    headerTimeout: TimeAmount = .seconds(5), bodyTimeout: TimeAmount = .seconds(5),
    overallTimeout: TimeAmount = .seconds(30)
  ) {
    precondition(maximumConnections > 0 && maximumConcurrentWork > 0)
    precondition(
      headerTimeout.nanoseconds > 0 && bodyTimeout.nanoseconds > 0 && overallTimeout.nanoseconds > 0
    )
    self.maximumConnections = maximumConnections
    self.maximumConcurrentWork = maximumConcurrentWork
    self.headerTimeout = headerTimeout
    self.bodyTimeout = bodyTimeout
    self.overallTimeout = overallTimeout
  }
}

/// Access is confined to the server's single event loop, including close callbacks.
final class BridgeConnectionBudget {
  let eventLoop: EventLoop
  private let maximum: Int
  private var channels: [ObjectIdentifier: Channel] = [:]
  private(set) var scheduledDeadlines = 0
  var activeCount: Int {
    eventLoop.preconditionInEventLoop()
    return channels.count
  }

  init(maximum: Int, eventLoop: EventLoop) {
    self.maximum = maximum
    self.eventLoop = eventLoop
  }
  func acquire(_ channel: Channel) -> Bool {
    eventLoop.preconditionInEventLoop()
    guard channels.count < maximum else { return false }
    let id = ObjectIdentifier(channel)
    channels[id] = channel
    let bound = NIOLoopBound(self, eventLoop: eventLoop)
    channel.closeFuture.whenComplete { _ in bound.value.channels.removeValue(forKey: id) }
    return true
  }
  func deadlineAdded() {
    eventLoop.preconditionInEventLoop()
    scheduledDeadlines += 1
  }
  func deadlineRemoved() {
    eventLoop.preconditionInEventLoop()
    precondition(scheduledDeadlines > 0)
    scheduledDeadlines -= 1
  }
  func closeAll() -> EventLoopFuture<Void> {
    eventLoop.preconditionInEventLoop()
    return EventLoopFuture.andAllSucceed(channels.values.map { $0.close() }, on: eventLoop)
  }
}

/// A cancelled socket cannot force a non-cooperative vault await to finish. Keep
/// those outstanding tasks bounded across stop/restart, independently of sockets.
final class BridgeWorkBudget: @unchecked Sendable {
  private let lock = NSLock()
  private let maximum: Int
  private var active = 0
  init(maximum: Int) { self.maximum = maximum }
  var activeCount: Int { lock.withLock { active } }
  func acquire() -> BridgeWorkLease? {
    lock.withLock {
      guard active < maximum else { return nil }
      active += 1
      return BridgeWorkLease(budget: self)
    }
  }
  fileprivate func release() {
    lock.withLock {
      precondition(active > 0)
      active -= 1
    }
  }
}

final class BridgeWorkLease: Sendable {
  private let budget: BridgeWorkBudget
  init(budget: BridgeWorkBudget) { self.budget = budget }
  deinit { budget.release() }
}

struct BridgeResourceUsage: Sendable {
  let connections: Int
  let scheduledDeadlines: Int
  let outstandingWork: Int
}
