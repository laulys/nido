import AVFoundation
import AppKit
import SwiftUI

/// Espejo: the front camera, mirrored, to check how you look before a call.
/// The camera only runs while this view is on screen.
struct MirrorPanel: View {
    @ObservedObject var calendar: CalendarModel
    @State private var access = AVCaptureDevice.authorizationStatus(for: .video)
    /// Digital zoom on the picture, 1× to 3× (the Mac's cameras have no optical zoom).
    @State private var zoom: CGFloat = 1
    /// Where the zoomed picture has been moved, in points of the view.
    @State private var pan: CGSize = .zero
    @State private var panStart: CGSize?
    @State private var dialStart: CGFloat?
    @State private var frame: CGRect = .zero
    @State private var monitor: Any?
    static let maxZoom: CGFloat = 3

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Color.white.opacity(0.06))
                switch access {
                case .authorized:
                    CameraPreview(zoom: zoom, pan: pan)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                        // Zoomed in, dragging the picture moves it.
                        .gesture(DragGesture(minimumDistance: 2)
                            .onChanged { v in
                                guard zoom > 1 else { return }
                                let start = panStart ?? pan
                                if panStart == nil { panStart = start }
                                pan = clamped(CGSize(width: start.width + v.translation.width, height: start.height + v.translation.height))
                            }
                            .onEnded { _ in panStart = nil })
                        .overlay(alignment: .bottom) { zoomDial.padding(.bottom, 12) }
                        .overlay(alignment: .topTrailing) {
                            if pan != .zero {
                                Button { withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { pan = .zero } } label: {
                                    Text("VOLVER A CENTRAR")
                                        .font(.system(size: 12, weight: .semibold)).tracking(0.6)
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 14).frame(height: 30)
                                        .background(Capsule().fill(Color.black.opacity(0.45)))
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(.nido)
                                .padding(14)
                                .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .topTrailing)))
                            }
                        }
                        .animation(.easeOut(duration: 0.2), value: pan == .zero)
                case .notDetermined:
                    VStack(spacing: 14) {
                        BirdEyes(scale: 1.6)
                        Button("Encender el espejo") {
                            AVCaptureDevice.requestAccess(for: .video) { _ in
                                DispatchQueue.main.async { access = AVCaptureDevice.authorizationStatus(for: .video) }
                            }
                        }
                        .buttonStyle(PillButtonStyle())
                    }
                default:
                    Text("Nido no puede usar la cámara. Actívala en Ajustes del Sistema › Privacidad y seguridad › Cámara.")
                        .font(Theme.text(16, .regular)).foregroundStyle(.white.opacity(0.7))
                        .multilineTextAlignment(.center).padding(40)
                }
            }
            .frame(width: 620)
            .background(GeometryReader { g in
                Color.clear
                    .onAppear { frame = g.frame(in: .global) }
                    .onChange(of: g.frame(in: .global)) { _, f in frame = f }
            })
        }
        .frame(maxWidth: .infinity)
        .onAppear {
            // Pinch, ⌘ + two fingers or a mouse wheel over the picture zoom it.
            guard monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: [.magnify, .scrollWheel]) { event in
                guard access == .authorized, event.window is NotchPanel, let content = event.window?.contentView else { return event }
                let p = CGPoint(x: event.locationInWindow.x, y: content.bounds.height - event.locationInWindow.y)
                guard frame.contains(p) else { return event }
                if event.type == .magnify {
                    setZoom(zoom * (1 + event.magnification), animated: false)
                    return nil
                }
                let wheel = !event.hasPreciseScrollingDeltas
                guard wheel || event.modifierFlags.contains(.command) || event.modifierFlags.contains(.control) else { return event }
                setZoom(zoom * exp(event.scrollingDeltaY * (wheel ? 10 : 1) * 0.01), animated: false)
                return nil
            }
        }
        .onDisappear {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
        }
    }

    private func setZoom(_ z: CGFloat, animated: Bool = true) {
        let value = min(Self.maxZoom, max(1, z))
        let change = { zoom = value; pan = clamped(pan) }
        if animated { withAnimation(.spring(response: 0.35, dampingFraction: 0.85), change) } else { change() }
    }

    /// How far the zoomed picture may move: never past its own edge.
    private func clamped(_ p: CGSize) -> CGSize {
        let maxX = frame.width * (zoom - 1) / 2, maxY = frame.height * (zoom - 1) / 2
        return CGSize(width: min(maxX, max(-maxX, p.width)), height: min(maxY, max(-maxY, p.height)))
    }

    /// «1,0×»: the zoom said the Spanish way, one decimal.
    private var zoomLabel: String {
        String(format: "%.1f×", Double(zoom)).replacingOccurrences(of: ".", with: ",")
    }

    /// Like the iPhone camera: the zoom in a round badge, and under it a dial of ticks that slides
    /// as you zoom. Drag the dial to zoom; click the badge to jump between 1× and 2×.
    private var zoomDial: some View {
        let step: CGFloat = 12                     // points per 0,1×
        let ticks = Int((Self.maxZoom - 1) * 10)  // 1,0× … 3,0×
        return VStack(spacing: 8) {
            Button { setZoom(zoom < 1.5 ? 2 : 1) } label: {
                Text(zoomLabel)
                    .font(Theme.dots(18, .black)).monospacedDigit()
                    .foregroundStyle(Color(hex: 0xFFD60A))
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Color.black.opacity(0.5)))
                    .contentShape(Circle())
            }
            .buttonStyle(.nido)
            .help("Cambiar entre 1× y 2×")
            .accessibilityLabel("Zoom \(zoomLabel)")
            .accessibilityAdjustableAction { direction in
                setZoom(zoom + (direction == .increment ? 0.1 : -0.1))
            }

            ZStack {
                HStack(alignment: .bottom, spacing: step - 1.5) {
                    ForEach(0...ticks, id: \.self) { i in
                        Capsule().fill(Color.white.opacity(i % 5 == 0 ? 0.95 : 0.6))
                            .frame(width: 1.5, height: i % 5 == 0 ? 16 : 9)
                    }
                }
                // The value under the middle of the dial is the zoom.
                .offset(x: CGFloat(ticks) * step / 2 - (zoom - 1) * 10 * step)
            }
            .frame(width: 280, height: 20)
            .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.18),
                                         .init(color: .black, location: 0.82), .init(color: .clear, location: 1)],
                                 startPoint: .leading, endPoint: .trailing))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 1)
                .onChanged { v in
                    let start = dialStart ?? zoom
                    if dialStart == nil { dialStart = start }
                    setZoom(start - v.translation.width / (10 * step), animated: false)
                }
                .onEnded { _ in dialStart = nil })
            .help("Arrastra para hacer zoom")
        }
    }
}

struct PillButtonStyle: ButtonStyle {
    var dark = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(dark ? Color.white : Theme.text)
            .padding(.horizontal, 16).frame(height: 36)
            .background(Capsule().fill(dark ? Theme.ink.opacity(0.9) : Color.white.opacity(0.9)))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

/// Live, mirrored front camera.
struct CameraPreview: NSViewRepresentable {
    /// 1× shows the whole picture; more crops into its middle.
    var zoom: CGFloat = 1
    /// Where the zoomed picture has been moved.
    var pan: CGSize = .zero
    func makeNSView(context: Context) -> PreviewView { PreviewView() }
    func updateNSView(_ nsView: PreviewView, context: Context) { nsView.zoom = zoom; nsView.pan = pan }
    static func dismantleNSView(_ nsView: PreviewView, coordinator: ()) { nsView.stop() }

    final class PreviewView: NSView {
        private let session = AVCaptureSession()
        private let previewLayer: AVCaptureVideoPreviewLayer
        var zoom: CGFloat = 1 { didSet { if zoom != oldValue { needsLayout = true } } }
        var pan: CGSize = .zero { didSet { if pan != oldValue { needsLayout = true } } }

        override init(frame: NSRect) {
            previewLayer = AVCaptureVideoPreviewLayer(session: session)
            super.init(frame: frame)
            wantsLayer = true
            layer = CALayer()
            layer?.backgroundColor = NSColor.black.cgColor
            layer?.masksToBounds = true
            previewLayer.videoGravity = .resizeAspectFill
            layer?.addSublayer(previewLayer)
            configure()
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

        override func layout() {
            super.layout()
            // Zoom: the picture grows around the middle and the view crops it.
            CATransaction.begin(); CATransaction.setDisableActions(true)
            let w = bounds.width * zoom, h = bounds.height * zoom
            // (SwiftUI's down is AppKit's up here.)
            previewLayer.frame = CGRect(x: bounds.midX - w / 2 + pan.width, y: bounds.midY - h / 2 - pan.height, width: w, height: h)
            CATransaction.commit()
        }

        private func configure() {
            session.beginConfiguration()
            session.sessionPreset = .high
            if let device = AVCaptureDevice.default(for: .video),
               let input = try? AVCaptureDeviceInput(device: device),
               session.canAddInput(input) {
                session.addInput(input)
            }
            session.commitConfiguration()
            if let connection = previewLayer.connection, connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = true
            }
            let session = self.session
            DispatchQueue.global(qos: .userInitiated).async { session.startRunning() }
        }

        func stop() {
            let session = self.session
            DispatchQueue.global(qos: .userInitiated).async { session.stopRunning() }
        }

        deinit { session.stopRunning() }
    }
}
