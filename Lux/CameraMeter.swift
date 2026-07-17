import SwiftUI
import AVFoundation
import CoreVideo

// MARK: - Modèle : session caméra + mesure de lumière
//
// Principe d'un posemètre réfléchi :
// en mode auto-exposition continue, le capteur choisit lui-même ISO + temps de
// pose (l'ouverture de l'objectif iPhone est fixe). On lit ce triangle en
// continu et on en déduit l'EV moyen de la scène, normalisé à ISO 100 :
//
//     EV100 = log2(N² / t) − log2(ISO / 100)
//
// Mesure SPOT : on lit en plus la luminance de la zone centrale de l'image
// (plan Y du buffer vidéo) et on décale l'EV du rapport spot / moyenne :
//
//     EV_spot = EV_moyen + log2(Y_spot / Y_moyen)
//
// (un centre plus clair que la moyenne ⇒ EV plus élevé).

final class CameraMeter: NSObject, ObservableObject {
    @Published var ev100: Double = 12          // EV mesuré (ISO 100)
    @Published var authorized = false          // accès caméra accordé
    @Published var running = false             // session active
    @Published var locked = false              // valeur figée (tap)
    @Published var spotMode = false            // false = moyenne (défaut), true = spot

    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "lux.camerameter")
    private var device: AVCaptureDevice?
    private var lastPublish = Date.distantPast
    private var smoothed: Double?

    func toggleLock() { locked.toggle() }

    func start() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            authorized = true
            queue.async { self.configure() }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    self.authorized = granted
                    if granted { self.queue.async { self.configure() } }
                }
            }
        default:
            authorized = false
        }
    }

    func stop() {
        queue.async {
            if self.session.isRunning { self.session.stopRunning() }
            DispatchQueue.main.async { self.running = false }
        }
    }

    private func configure() {
        guard !session.isRunning else { return }
        session.beginConfiguration()
        session.sessionPreset = .high

        guard let dev = AVCaptureDevice.default(.builtInWideAngleCamera,
                                                for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: dev),
              session.canAddInput(input) else {
            session.commitConfiguration()
            return
        }
        session.addInput(input)
        device = dev

        try? dev.lockForConfiguration()
        if dev.isExposureModeSupported(.continuousAutoExposure) {
            dev.exposureMode = .continuousAutoExposure
        }
        dev.unlockForConfiguration()

        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        // plan Y directement exploitable pour la luminance
        output.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String:
                Int(kCVPixelFormatType_420YpCbCr8BiPlanarFullRange)
        ]
        output.setSampleBufferDelegate(self, queue: queue)
        if session.canAddOutput(output) { session.addOutput(output) }

        session.commitConfiguration()
        session.startRunning()
        DispatchQueue.main.async { self.running = true }
    }

    /// Décalage EV de la zone centrale par rapport à la moyenne de l'image.
    private func spotOffset(_ buffer: CVPixelBuffer) -> Double {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddressOfPlane(buffer, 0) else { return 0 }
        let w = CVPixelBufferGetWidthOfPlane(buffer, 0)
        let h = CVPixelBufferGetHeightOfPlane(buffer, 0)
        let rowBytes = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
        let ptr = base.assumingMemoryBound(to: UInt8.self)

        let spotFrac = 0.22
        let sw = Int(Double(min(w, h)) * spotFrac)
        let cx = w / 2, cy = h / 2
        let x0 = max(0, cx - sw / 2), x1 = min(w, cx + sw / 2)
        let y0 = max(0, cy - sw / 2), y1 = min(h, cy + sw / 2)

        let step = 6
        var spotSum = 0.0, spotN = 0.0
        var frameSum = 0.0, frameN = 0.0
        var y = 0
        while y < h {
            let row = ptr + y * rowBytes
            var x = 0
            while x < w {
                let lin = pow(Double(row[x]) / 255.0, 2.2)   // linéarisation gamma
                frameSum += lin; frameN += 1
                if x >= x0 && x < x1 && y >= y0 && y < y1 {
                    spotSum += lin; spotN += 1
                }
                x += step
            }
            y += step
        }
        guard frameN > 0, spotN > 0 else { return 0 }
        let frameAvg = max(frameSum / frameN, 1e-6)
        let spotAvg  = max(spotSum / spotN, 1e-6)
        return min(max(log2(spotAvg / frameAvg), -5), 5)
    }
}

extension CameraMeter: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput,
                       didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        if locked { return }                       // valeur figée : on n'actualise plus
        guard let dev = device else { return }

        let iso = Double(dev.iso)
        let t   = CMTimeGetSeconds(dev.exposureDuration)
        let n   = Double(dev.lensAperture)
        guard iso > 0, t > 0, n > 0, t.isFinite else { return }

        var ev = log2((n * n) / t) - log2(iso / 100.0)      // EV moyen
        if spotMode, let buf = CMSampleBufferGetImageBuffer(sampleBuffer) {
            ev += spotOffset(buf)                            // décalage spot (centre)
        }

        let value = smoothed.map { $0 * 0.85 + ev * 0.15 } ?? ev
        smoothed = value

        let now = Date()
        if now.timeIntervalSince(lastPublish) > 0.16 {
            lastPublish = now
            let clamped = min(max(value, 0), 20)
            DispatchQueue.main.async { self.ev100 = clamped }
        }
    }
}

// MARK: - Aperçu caméra (couche vidéo native)

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let v = PreviewView()
        v.videoPreviewLayer.session = session
        v.videoPreviewLayer.videoGravity = .resizeAspectFill
        return v
    }
    func updateUIView(_ uiView: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var videoPreviewLayer: AVCaptureVideoPreviewLayer {
            layer as! AVCaptureVideoPreviewLayer
        }
    }
}

// MARK: - Priorité de réglage

enum Priority: Int, CaseIterable, Identifiable {
    case balanced, speed, aperture
    var id: Int { rawValue }
    var label: String {
        switch self {
        case .balanced: return L("Équilibré")
        case .speed:    return L("À la vitesse")
        case .aperture: return L("À l'ouverture")
        }
    }
    var tip: String {
        switch self {
        case .balanced: return L("Compromis autour de 1/125 — polyvalent, tenable à main levée.")
        case .speed:    return L("Tu choisis la vitesse ; l'ouverture s'ajuste pour une expo correcte.")
        case .aperture: return L("Tu choisis l'ouverture ; la vitesse s'ajuste pour une expo correcte.")
        }
    }
}

// MARK: - Écran "Live" : posemètre réel

struct LiveMeterView: View {
    @StateObject private var meter = CameraMeter()
    @State private var iso: Int = 100
    @State private var priority: Priority = .balanced
    @State private var apert: Double = 5.6      // ouverture choisie (priorité ouverture)
    @State private var shutter: Double = 1.0/500   // vitesse choisie (priorité vitesse)

    private let shutterStops: [Double] = [
        1.0/4000, 1.0/2000, 1.0/1000, 1.0/500, 1.0/250, 1.0/125,
        1.0/60, 1.0/30, 1.0/15, 1.0/8, 1.0/4, 1.0/2, 1
    ]

    private func nearestFStop(_ n: Double) -> Double {
        var best = Exp.fStops[0]; var d = Double.infinity
        for f in Exp.fStops {
            let dd = abs(log2(f) - log2(max(n, 0.1)))
            if dd < d { d = dd; best = f }
        }
        return best
    }

    /// Couple ouverture / vitesse selon la priorité, l'EV mesuré et l'ISO.
    private var suggestion: (f: Double, label: String) {
        let ev = meter.ev100
        let isoD = Double(iso)
        switch priority {
        case .balanced:
            let target = 1.0 / 125.0
            var best = Exp.fStops[0]; var bestErr = Double.infinity
            for f in Exp.fStops {
                let t = Exp.timeFor(f, ev: ev, iso: isoD)
                let e = abs(log2(t / target))
                if e < bestErr { bestErr = e; best = f }
            }
            return (best, Exp.snapShutter(Exp.timeFor(best, ev: ev, iso: isoD)))
        case .speed:
            let t = shutter
            let nRaw = (t * pow(2, ev) * isoD / 100).squareRoot()
            let f = nearestFStop(nRaw)
            return (f, Exp.snapShutter(t))
        case .aperture:
            let f = apert
            return (f, Exp.snapShutter(Exp.timeFor(f, ev: ev, iso: isoD)))
        }
    }

    private var previewH: CGFloat { 200 }

    private func pill(_ text: String, on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(text)
                .font(.mono(12)).fontWeight(on ? .bold : .regular)
                .lineLimit(1).minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity).padding(.vertical, 7)
                .foregroundStyle(on ? Color(0x1A1206) : T.steel)
                .background(RoundedRectangle(cornerRadius: 8)
                    .fill(on ? T.amber : Color(0x17181B)))
        }
        .buttonStyle(.plain)
    }

    private func chipRow<Item: Hashable>(_ caption: String, _ items: [Item],
                                         _ selected: Item, _ label: @escaping (Item) -> String,
                                         _ pick: @escaping (Item) -> Void) -> some View {
        HStack(spacing: 6) {
            Text(caption).textCase(.uppercase).font(.mono(9)).foregroundStyle(T.steel)
                .frame(width: 42, alignment: .leading)
            HStack(spacing: 4) {
                ForEach(items, id: \.self) { it in
                    pill(label(it), on: it == selected) { pick(it) }
                }
            }
        }
    }

    private func readout(_ caption: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(caption).textCase(.uppercase).font(.mono(9)).foregroundStyle(T.steel)
            Text(value).font(.disp(24)).foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.6)
        }
    }

    var body: some View {
        VStack(spacing: 9) {

            // Aperçu caméra + réticule spot + EV + verrou
            ZStack {
                if meter.authorized {
                    CameraPreview(session: meter.session)
                        .frame(maxWidth: .infinity)
                        .frame(height: previewH)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                } else {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(T.panel)
                        .frame(maxWidth: .infinity)
                        .frame(height: previewH)
                        .overlay(
                            Text("Autorise la caméra\ndans Réglages")
                                .multilineTextAlignment(.center)
                                .foregroundStyle(T.steel)
                        )
                }

                // réticule de la zone spot (mode spot uniquement)
                if meter.spotMode {
                    GeometryReader { geo in
                        let s = min(geo.size.width, geo.size.height) * 0.22
                        RoundedRectangle(cornerRadius: 6)
                            .stroke(meter.locked ? T.amber : .white.opacity(0.85),
                                    lineWidth: 2)
                            .frame(width: s, height: s)
                            .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    }
                }

                // EV en bas à gauche
                VStack {
                    Spacer()
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("EV \(frNum(meter.ev100))")
                                .font(.disp(26))
                                .foregroundStyle(T.amber)
                            Text(L(Exp.evLabel(meter.ev100).name).uppercased())
                                .font(.mono(9))
                                .foregroundStyle(.white.opacity(0.85))
                        }
                        .padding(10)
                        .background(.black.opacity(0.35),
                                    in: RoundedRectangle(cornerRadius: 12))
                        Spacer()
                        if meter.locked {
                            Text("🔒 FIGÉ")
                                .font(.mono(11))
                                .foregroundStyle(T.amber)
                                .padding(.horizontal, 10).padding(.vertical, 6)
                                .background(.black.opacity(0.4),
                                            in: Capsule())
                        }
                    }
                    .padding(12)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { meter.toggleLock() }

            // Barre de lecture : le résultat, juste sous l'aperçu
            HStack(alignment: .top, spacing: 16) {
                readout(L("Ouverture"), "ƒ/\(fStr(suggestion.f))", T.amber)
                readout(L("Vitesse"), suggestion.label, T.ink)
                Spacer()
                readout("ISO", "\(iso)", T.steelHi)
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(T.panel))

            // Mesure de la lumière
            Text(L("Mesure de la lumière")).textCase(.uppercase)
                .font(.mono(9)).foregroundStyle(T.steel)
                .frame(maxWidth: .infinity, alignment: .leading)
            Segmented(selection: Binding(
                get: { meter.spotMode ? 1 : 0 },
                set: { meter.spotMode = ($0 == 1) }),
                items: [L("Moyenne de l'image"), L("Partie centrale")])

            // Priorité
            Text(L("Priorité")).textCase(.uppercase)
                .font(.mono(9)).foregroundStyle(T.steel)
                .frame(maxWidth: .infinity, alignment: .leading)
            Segmented(selection: Binding(
                get: { priority.rawValue },
                set: { priority = Priority(rawValue: $0) ?? .balanced }),
                items: Priority.allCases.map { $0.label })

            // Ouverture (priorité ouverture) — bague façon objectif
            if priority == .aperture {
                HStack(spacing: 6) {
                    Text(L("ouv.")).textCase(.uppercase).font(.mono(9)).foregroundStyle(T.steel)
                        .frame(width: 42, alignment: .leading)
                    LensDial(value: $apert, stops: Exp.fStops,
                             label: { "ƒ/\(fStr($0))" })
                }
            }

            // Vitesse (priorité vitesse) — bague façon objectif
            if priority == .speed {
                HStack(spacing: 6) {
                    Text(L("Vitesse")).textCase(.uppercase).font(.mono(9)).foregroundStyle(T.steel)
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .frame(width: 42, alignment: .leading)
                    LensDial(value: $shutter, stops: shutterStops,
                             label: { Exp.snapShutter($0) }, spacing: 58)
                }
            }

            // ISO
            chipRow("ISO", Exp.isos, iso, { "\($0)" }, { iso = $0 })

            // Astuce sur une ligne
            Text(priority.tip)
                .font(.mono(10)).foregroundStyle(T.steel)
                .lineLimit(1).minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { meter.start() }
        .onDisappear { meter.stop() }
    }
}

// MARK: - Bague de diaphragme (roue façon objectif)

private struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.maxY))   // pointe vers le bas
        p.addLine(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.closeSubpath()
        return p
    }
}

/// Réglette horizontale qui se fait tourner comme une bague de diaphragme.
/// Les valeurs défilent sous un repère central ; cran + haptique à chaque pas.
struct LensDial: View {
    @Binding var value: Double
    let stops: [Double]
    let label: (Double) -> String
    var spacing: CGFloat = 46

    @State private var committedOffset: CGFloat = 0
    @GestureState private var dragX: CGFloat = 0

    private var index: Int { stops.firstIndex(of: value) ?? 0 }

    private func clampedIndex(_ o: CGFloat) -> Int {
        min(max(Int((-o / spacing).rounded()), 0), stops.count - 1)
    }

    var body: some View {
        GeometryReader { geo in
            let center = geo.size.width / 2
            let offset = committedOffset + dragX

            Canvas { ctx, size in
                let midY = size.height / 2

                // barillet métallique
                let barrel = Path(roundedRect: CGRect(x: 0, y: 4, width: size.width,
                                                      height: size.height - 8),
                                  cornerRadius: 12)
                ctx.fill(barrel, with: .linearGradient(
                    Gradient(colors: [Color(0x0D0E10), Color(0x2A2D33), Color(0x0D0E10)]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: size.height)))
                ctx.stroke(barrel, with: .color(T.engrave), lineWidth: 1)

                // graduations + valeurs
                for (i, f) in stops.enumerated() {
                    let x = center + CGFloat(i) * spacing + offset
                    if x < -spacing || x > size.width + spacing { continue }
                    let dist = min(abs(x - center) / center, 1)      // 0 centre → 1 bords
                    let fade = max(0.18, 1 - dist * dist)            // effet courbure barillet
                    let sel = (f == value)

                    var tick = Path()
                    tick.move(to: CGPoint(x: x, y: midY - 15))
                    tick.addLine(to: CGPoint(x: x, y: midY + 13))
                    ctx.stroke(tick,
                               with: .color((sel ? T.amber : Color(0x6A6F79)).opacity(fade)),
                               lineWidth: sel ? 2.5 : 1)

                    var txt = Text(label(f)).font(.mono(sel ? 15 : 12))
                    if sel { txt = txt.bold() }
                    txt = txt.foregroundColor((sel ? T.amber : T.steel).opacity(fade))
                    ctx.draw(txt, at: CGPoint(x: x, y: midY + 27))
                }
            }
            .overlay(alignment: .top) {
                Triangle().fill(T.amber)
                    .frame(width: 14, height: 8)
                    .shadow(color: T.amber.opacity(0.5), radius: 3)
                    .offset(y: 1)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .updating($dragX) { v, s, _ in s = v.translation.width }
                    .onChanged { v in
                        let i = clampedIndex(committedOffset + v.translation.width)
                        if stops[i] != value {
                            value = stops[i]
                            #if canImport(UIKit)
                            UISelectionFeedbackGenerator().selectionChanged()
                            #endif
                        }
                    }
                    .onEnded { v in
                        let i = clampedIndex(committedOffset + v.translation.width)
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                            committedOffset = -CGFloat(i) * spacing
                        }
                        value = stops[i]
                    }
            )
            .onAppear { committedOffset = -CGFloat(index) * spacing }
        }
        .frame(height: 66)
    }
}
