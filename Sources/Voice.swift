import AVFoundation
import Combine

final class Voice: ObservableObject {
  private var engine: AVAudioEngine?
  @Published var listening = false
  @Published var error = ""
  private var lastSound = Date.distantPast
  private var generation = 0
  var moving: Bool { !listening || Date().timeIntervalSince(lastSound) < 0.42 }
  func start() {
    generation += 1
    let g = generation
    AVCaptureDevice.requestAccess(for: .audio) { [weak self] ok in
      DispatchQueue.main.async { [weak self] in
        guard let self else { return }
        guard g == self.generation else { return }
        guard ok else {
          self.error = "Micro refusé"
          return
        }
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
          self.error = "Micro indisponible"
          return
        }
        input.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
          guard let p = buffer.floatChannelData?[0] else { return }
          let count = Int(buffer.frameLength)
          var sum: Float = 0
          for i in 0..<count { sum += p[i] * p[i] }
          if sum > Float(count) * 0.00012 { DispatchQueue.main.async { self?.lastSound = Date() } }
        }
        do {
          try engine.start()
          self.engine = engine
          self.listening = true
          self.error = ""
        } catch {
          input.removeTap(onBus: 0)
          self.error = "Micro indisponible"
        }
      }
    }
  }
  func stop() {
    generation += 1
    engine?.stop()
    engine?.inputNode.removeTap(onBus: 0)
    engine = nil
    listening = false
  }
}
