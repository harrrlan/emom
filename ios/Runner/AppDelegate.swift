import Flutter
import UIKit
import AVFoundation

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var workoutAudio: WorkoutAudio?
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  // With the UIScene lifecycle (required from iOS 27) there is no window yet in
  // didFinishLaunching, so plugins and channels attach to the engine here.
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let audio = WorkoutAudio()
    workoutAudio = audio
    let channel = FlutterMethodChannel(name: "com.harlan.emom/workout",
                                       binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { call, result in
      do {
        switch call.method {
        case "start":
          try audio.start(call.arguments as? [String: Any] ?? [:])
        case "options":
          audio.options(call.arguments as? [String: Any] ?? [:])
        case "timeline":
          try audio.updateTimeline(call.arguments as? [String: Any] ?? [:])
        case "stop":
          audio.stop()
        case "complete":
          // The audio timeline finishes independently of a suspended Flutter UI.
          UIApplication.shared.isIdleTimerDisabled = false
        default:
          result(FlutterMethodNotImplemented)
          return
        }
        result(nil)
      } catch {
        audio.stop()
        result(FlutterError(code: "workout_audio", message: error.localizedDescription, details: nil))
      }
    }
  }
}

/// One countdown track, a looped interval track and a separate finish signal.
/// AVAudioPlayer continues the PCM timeline when the device is locked.
private class WorkoutAudio: NSObject, AVAudioPlayerDelegate {
  private var player: AVAudioPlayer?
  private var intervalURL: URL?
  private var currentRound = 1
  private var currentRoundSeconds = 60
  private var rounds = 20
  private var roundSeconds = 60
  private var soundsEnabled = true
  private var stage = "stopped"
  private var interrupted = false
  private var savedArguments: [String: Any] = [:]
  private var startedAt: TimeInterval = 0

  override init() {
    super.init()
    NotificationCenter.default.addObserver(self, selector: #selector(interruption(_:)),
      name: AVAudioSession.interruptionNotification, object: nil)
  }

  func start(_ arguments: [String: Any]) throws {
    stop()
    savedArguments = arguments
    rounds = min(999, max(1, arguments["rounds"] as? Int ?? 20))
    roundSeconds = min(3600, max(10, arguments["roundSeconds"] as? Int ?? 60))
    currentRound = min(rounds, max(1, arguments["currentRound"] as? Int ?? 1))
    currentRoundSeconds = min(3600, max(10, arguments["currentRoundSeconds"] as? Int ?? roundSeconds))
    soundsEnabled = arguments["soundsEnabled"] as? Bool ?? true
    let elapsed = Double(arguments["elapsedMilliseconds"] as? Int ?? 0) / 1000
    intervalURL = try intervalTrack(seconds: currentRoundSeconds)
    let session = AVAudioSession.sharedInstance()
    try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
    try session.setActive(true)
    UIApplication.shared.isIdleTimerDisabled = arguments["keepScreenOn"] as? Bool ?? true
    startedAt = ProcessInfo.processInfo.systemUptime
    if elapsed < 10 {
      stage = "countdown"
      try play(assetURL("countdown.wav"), offset: elapsed)
    } else {
      let offset = Double(arguments["roundElapsedMilliseconds"] as? Int ?? 0) / 1000
      try playRound(offset: offset)
    }
  }

  func updateTimeline(_ arguments: [String: Any]) throws {
    guard stage == "countdown" || stage == "rounds" else { return }
    rounds = min(999, max(currentRound, arguments["rounds"] as? Int ?? rounds))
    roundSeconds = min(3600, max(10, arguments["roundSeconds"] as? Int ?? roundSeconds))
    savedArguments["rounds"] = rounds
    savedArguments["roundSeconds"] = roundSeconds
    if let requestedRound = arguments["currentRound"] as? Int, requestedRound != currentRound {
      var updated = arguments
      updated["soundsEnabled"] = soundsEnabled
      updated["keepScreenOn"] = savedArguments["keepScreenOn"]
      try start(updated)
    }
  }

  func options(_ arguments: [String: Any]) {
    savedArguments["soundsEnabled"] = arguments["soundsEnabled"]
    savedArguments["keepScreenOn"] = arguments["keepScreenOn"]
    soundsEnabled = arguments["soundsEnabled"] as? Bool ?? true
    player?.volume = soundsEnabled ? 1 : 0
    UIApplication.shared.isIdleTimerDisabled = stage != "stopped" && stage != "finish" &&
      (arguments["keepScreenOn"] as? Bool ?? true)
  }

  func stop() {
    stage = "stopped"
    interrupted = false
    player?.stop()
    player = nil
    UIApplication.shared.isIdleTimerDisabled = false
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  private func play(_ url: URL, offset: Double = 0, loops: Int = 0) throws {
    let next = try AVAudioPlayer(contentsOf: url)
    next.delegate = self
    next.numberOfLoops = loops
    next.volume = soundsEnabled ? 1 : 0
    next.currentTime = offset
    next.prepareToPlay()
    guard next.play() else {
      throw NSError(domain: "EMOMAudio", code: 1,
                    userInfo: [NSLocalizedDescriptionKey: "Could not start workout audio"])
    }
    player = next
  }

  private func playRound(offset: Double = 0) throws {
    intervalURL = try intervalTrack(seconds: currentRoundSeconds)
    guard let url = intervalURL else { stop(); return }
    stage = "rounds"
    try play(url, offset: offset)
  }

  func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
    do {
      switch stage {
      case "countdown":
        currentRoundSeconds = roundSeconds
        try playRound()
      case "rounds":
        if currentRound < rounds {
          currentRound += 1
          currentRoundSeconds = roundSeconds
          try playRound()
        } else {
          stage = "finish"
          UIApplication.shared.isIdleTimerDisabled = false
          try play(assetURL("finish.wav"))
        }
      default:
        stop()
      }
    } catch { stop() }
  }

  @objc private func interruption(_ notification: Notification) {
    guard let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
          let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
    if type == .began {
      interrupted = stage != "stopped"
      savedArguments["currentRound"] = currentRound
      savedArguments["currentRoundSeconds"] = currentRoundSeconds
      savedArguments["roundElapsedMilliseconds"] = Int((player?.currentTime ?? 0) * 1000)
      savedArguments["elapsedMilliseconds"] = stage == "countdown"
          ? Int((player?.currentTime ?? 0) * 1000) : 10000
      startedAt = ProcessInfo.processInfo.systemUptime
    } else if interrupted {
      var arguments = savedArguments
      var offset = (arguments["roundElapsedMilliseconds"] as? Int ?? 0) +
          Int((ProcessInfo.processInfo.systemUptime - startedAt) * 1000)
      if stage == "countdown" {
        let preparation = (arguments["elapsedMilliseconds"] as? Int ?? 0) +
            Int((ProcessInfo.processInfo.systemUptime - startedAt) * 1000)
        arguments["elapsedMilliseconds"] = preparation
        offset = max(0, preparation - 10000)
      }
      var round = currentRound
      var duration = currentRoundSeconds
      while offset >= duration * 1000 && round <= rounds {
        offset -= duration * 1000
        round += 1
        duration = roundSeconds
      }
      arguments["currentRound"] = round
      arguments["currentRoundSeconds"] = duration
      arguments["roundElapsedMilliseconds"] = offset
      if round <= rounds {
        do { try start(arguments) } catch { stop() }
      } else { stop() }
    }
  }

  private func assetURL(_ name: String) throws -> URL {
    let key = FlutterDartProject.lookupKey(forAsset: "assets/audio/\(name)")
    guard let path = Bundle.main.path(forResource: key, ofType: nil) else {
      throw NSError(domain: "EMOMAudio", code: 2,
                    userInfo: [NSLocalizedDescriptionKey: "Missing workout sound: \(name)"])
    }
    return URL(fileURLWithPath: path)
  }

  private func intervalTrack(seconds: Int) throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("emom_interval_v2_\(seconds).wav")
    let length = UInt64(44 + seconds * 8000 * 2)
    let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
    if (attributes?[.size] as? NSNumber)?.uint64Value == length { return url }
    let cue = try Data(contentsOf: assetURL("round.wav"))
    try cue.write(to: url, options: .atomic)
    let file = try FileHandle(forWritingTo: url)
    defer { try? file.close() }
    // A zero-filled file extension keeps RAM independent of the interval length.
    try file.truncate(atOffset: length)
    for (position, value) in [(UInt64(4), UInt32(length - 8)), (UInt64(40), UInt32(length - 44))] {
      var littleEndian = value.littleEndian
      try file.seek(toOffset: position)
      try withUnsafeBytes(of: &littleEndian) { try file.write(contentsOf: Data($0)) }
    }
    let preCue = try Data(contentsOf: assetURL("pre_round.wav")).dropFirst(44)
    for remaining in stride(from: 3, through: 1, by: -1) {
      try file.seek(toOffset: UInt64(44 + (seconds - remaining) * 16000))
      try file.write(contentsOf: Data(preCue))
    }
    return url
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
    player?.stop()
  }
}
