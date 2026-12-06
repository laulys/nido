import SwiftUI
import UniformTypeIdentifiers

/// Black shape that grows out of the notch: small with the bird when closed, a full panel when open.
struct NotchRootView: View {
    @ObservedObject var vm: NotchViewModel
    @ObservedObject var store: NidoStore

    private var size: CGSize {
        switch vm.mode {
        case .open, .dropping: return vm.panelSize
        case .saved: return vm.savedSize
        case .alert: return vm.alertSize
        case .airdrop: return vm.airdropSize
        case .closed: return vm.showsCapsules ? vm.notchSize : vm.closedSize
        }
    }

    private var showsTimer: Bool { vm.mode == .closed && vm.timing }
    private var awakeOn: Bool { vm.awakeOn }
    private let flare: CGFloat = 8
    @AppStorage("nido.look") private var lookRaw = NidoLook.black.rawValue
    /// Glass only while open: closed, the notch has to stay pure black to join the hardware one.
    /// Its layers fade with the opening and closing instead of switching.
    private var glassOn: Bool { lookRaw == NidoLook.glass.rawValue }
    private var glassOpen: Bool { glassOn && vm.glassShown }
    private var radius: CGFloat {
        vm.isOpen ? 38 : (vm.mode == .saved || vm.mode == .alert || vm.mode == .airdrop ? 24 : 12)
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                NotchShape(flare: flare, bottomRadius: radius)
                    .fill(Color.black)
                    .opacity(glassOpen ? 0 : 1)
                    .animation(nil, value: glassOpen)
                    .background {
                        if glassOn {
                            ZStack {
                                // See-through glass: only a light frost over what is behind, so the
                                // desktop shows through instead of turning into a blur of its colour.
                                BehindBlur().opacity(0.35)
                                LinearGradient(
                                    stops: vm.mode == .open
                                        ? [.init(color: .black, location: 0),
                                           .init(color: .black, location: vm.notchSize.height / max(1, size.height)),
                                           .init(color: .black.opacity(0.42), location: 0.32),
                                           .init(color: .black.opacity(0.28), location: 1)]
                                        // Reminder, drop card, «Guardado», AirDrop: a little smokier, so
                                        // their few words read on any wallpaper.
                                        : [.init(color: .black, location: 0),
                                           .init(color: .black, location: vm.notchSize.height / max(1, size.height)),
                                           .init(color: .black.opacity(0.55), location: 0.55),
                                           .init(color: .black.opacity(0.42), location: 1)],
                                    startPoint: .top, endPoint: .bottom)
                            }
                            .clipShape(NotchShape(flare: flare, bottomRadius: radius))
                            .opacity(glassOpen ? 1 : 0)
                            .animation(nil, value: glassOpen)
                        }
                    }
                    .overlay {
                        if vm.mode == .airdrop && vm.airdropDone {
                            AirDropGlow()
                                .clipShape(NotchShape(flare: flare, bottomRadius: 24))
                                .transition(.opacity)
                        }
                    }
                    .shadow(color: Color(hex: 0x1A1233, opacity: vm.mode == .closed ? 0 : 0.22), radius: 24, y: 14)

                Group {
                    switch vm.mode {
                    case .open, .dropping:
                        OpenView(vm: vm, store: store)
                            .padding(.horizontal, flare)
                            // In: grows from the notch. Out: fades fast, before the shape has shrunk much.
                            .transition(.asymmetric(
                                insertion: .opacity.combined(with: .scale(scale: 0.96, anchor: .top)),
                                removal: .opacity.animation(.easeOut(duration: 0.12))))
                    case .saved:
                        SavedView(vm: vm, store: store)
                            .padding(.horizontal, flare)
                            .transition(.opacity)
                    case .alert:
                        NotchAlertView(vm: vm, alerts: store.alerts)
                            .padding(.horizontal, flare)
                            .transition(.opacity)
                    case .airdrop:
                        AirDropView(vm: vm, airdrop: store.airdrop)
                            .padding(.horizontal, flare)
                            .transition(.opacity)
                    case .closed:
                        if !vm.showsCapsules {
                            ClosedView(vm: vm, store: store)
                                .padding(.horizontal, flare)
                                .transition(.opacity)
                        }
                    }
                }
                // Nothing inside ever pokes out of the black shape while it grows or shrinks.
                .frame(width: size.width + flare * 2, height: size.height, alignment: .top)
                .clipShape(NotchShape(flare: flare, bottomRadius: radius))
            }
            .frame(width: size.width + flare * 2, height: size.height)
            // With the timer on: the notch as it is, and a small capsule with the time beside it.
            .overlay(alignment: .topTrailing) {
                if showsTimer {
                    TimerCapsule(focus: store.focus, awake: awakeOn)
                        .frame(width: vm.capsuleWidth, height: max(22, vm.notchSize.height - 6))
                        .offset(x: vm.capsuleWidth + vm.capsuleGap - flare, y: 3)
                        .transition(.opacity.combined(with: .scale(scale: 0.8, anchor: .leading)))
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // Anything dragged onto what the notch shows is caught here, even a screenshot straight
        // from its thumbnail.
        .background(DropCatcher(targeted: $vm.dropTargeted, onBegin: { vm.organizing = true }) { things in vm.drop(things) })
    }


}

/// Something is due: Nido's icon with a little bell, the title and time, «5 min» and «Hecho».
struct NotchAlertView: View {
    @ObservedObject var vm: NotchViewModel
    @ObservedObject var alerts: AlertCenter
    private let es = Locale(identifier: "es_ES")
    /// Apple's usual green, for «Hecho» and the bell.
    private let green = Color(hex: 0x34C759)
    /// The ringing wiggle, like an alarm clock.
    @State private var ring: Double = 0

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: vm.notchSize.height)
            if let a = alerts.current {
                HStack(alignment: .center, spacing: 17) {
                    BirdIcon(size: 42)
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "bell.fill")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 16, height: 16)
                                .background(Circle().fill(green))
                                .overlay(Circle().strokeBorder(Color.black, lineWidth: 1.5))
                                .rotationEffect(.degrees(ring * 1.8), anchor: .top)
                                .offset(x: 3, y: 3)
                        }
                        .rotationEffect(.degrees(ring), anchor: .bottom)
                    VStack(alignment: .leading, spacing: 4) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(a.title).font(Theme.text(14, .semibold)).foregroundStyle(.white).lineLimit(1)
                            Text(timeLabel(a)).font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.55))
                        }
                        HStack(spacing: 5) {
                            Button { alerts.snooze() } label: {
                                Label("5 min", systemImage: "zzz")
                                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
                                    .padding(.horizontal, 10).frame(height: 24)
                                    .background(Capsule().fill(Color.white.opacity(0.14)))
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.nido)
                            .help("Recuérdamelo en 5 minutos")
                            Button { alerts.done() } label: {
                                Label("Hecho", systemImage: "checkmark.circle.fill")
                                    .font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
                                    .padding(.horizontal, 11).frame(height: 24)
                                    .background(Capsule().fill(green))
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.nido)
                            .help(isEvent(a) ? "Quitar el aviso" : "Marcar como hecho")
                        }
                    }
                }
                .fixedSize()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.bottom, 12)
                .task(id: a.id) { await ringLikeAnAlarm() }
            }
        }
    }

    /// Short bursts of shaking, every second and a half, while the notice is up.
    private func ringLikeAnAlarm() async {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        while !Task.isCancelled {
            for k in 0..<8 {
                withAnimation(.easeInOut(duration: 0.05)) { ring = k.isMultiple(of: 2) ? 9 : -9 }
                try? await Task.sleep(nanoseconds: 55_000_000)
            }
            withAnimation(.spring(response: 0.25, dampingFraction: 0.5)) { ring = 0 }
            try? await Task.sleep(nanoseconds: 1_500_000_000)
        }
    }

    private func isEvent(_ a: NotchAlert) -> Bool { if case .event = a.source { return true }; return false }

    private func timeLabel(_ a: NotchAlert) -> String {
        let t = a.time.map { $0.formatted(.dateTime.hour().minute().locale(es)) } ?? "Ahora"
        return isEvent(a) ? "Empieza · " + t : t
    }
}

/// «Guardado en Clips»: the last thing saved, for a few seconds.
struct SavedView: View {
    @ObservedObject var vm: NotchViewModel
    @ObservedObject var store: NidoStore
    @State private var thumbnail: NSImage?

    var body: some View {
        VStack(spacing: 0) {
            // Top row sits beside the hardware notch.
            HStack {
                BirdEyes(scale: 0.9, look: CGSize(width: 0, height: 0.6))
                    .frame(width: 130, alignment: .leading).padding(.leading, 14)
                Spacer(minLength: vm.notchSize.width)
                Image(systemName: "checkmark")
                    .font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.mint)
                    .frame(width: 130, alignment: .trailing).padding(.trailing, 18)
            }
            .frame(height: vm.notchSize.height)

            if let clip = store.lastSaved {
                HStack(spacing: 12) {
                    Group {
                        if let thumbnail { Image(nsImage: thumbnail).resizable().scaledToFill() }
                        else { Color.white.opacity(0.15) }
                    }
                    .frame(width: 34, height: 34)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                    VStack(alignment: .leading, spacing: 1) {
                        Text("Guardado en Clips").font(.system(size: 11)).foregroundStyle(.white.opacity(0.55))
                        Text(clip.name).font(Theme.text(16, .semibold)).foregroundStyle(.white).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Button { vm.showClips = true; vm.open() } label: {
                        Text("Ver").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 14).frame(height: 30)
                            .background(Capsule().fill(Color.white.opacity(0.16)))
                    }
                    .buttonStyle(.nido)
                    .help("Abrir Clips")
                }
                .padding(.horizontal, 16)
                .frame(height: 48)
                .task(id: clip.id) { thumbnail = await ClipThumbnail.make(for: clip.url, size: 68) }
            }
        }
    }
}

/// The notch outline: top corners flare out like the hardware, bottom corners are rounded.
struct NotchShape: Shape {
    var flare: CGFloat
    var bottomRadius: CGFloat

    var animatableData: CGFloat {
        get { bottomRadius }
        set { bottomRadius = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height, f = flare
        let r = min(bottomRadius, (w - 2 * f) / 2, h - f)
        var p = Path()
        p.move(to: CGPoint(x: 0, y: 0))
        p.addQuadCurve(to: CGPoint(x: f, y: f), control: CGPoint(x: f, y: 0))
        p.addLine(to: CGPoint(x: f, y: h - r))
        p.addQuadCurve(to: CGPoint(x: f + r, y: h), control: CGPoint(x: f, y: h))
        p.addLine(to: CGPoint(x: w - f - r, y: h))
        p.addQuadCurve(to: CGPoint(x: w - f, y: h - r), control: CGPoint(x: w - f, y: h))
        p.addLine(to: CGPoint(x: w - f, y: f))
        p.addQuadCurve(to: CGPoint(x: w, y: 0), control: CGPoint(x: w - f, y: 0))
        p.closeSubpath()
        return p
    }
}

/// Closed notch: the Despierto cup on the left wing, the bird (or the time left) on the right one.
struct ClosedView: View {
    @ObservedObject var vm: NotchViewModel
    @ObservedObject var store: NidoStore

    var body: some View {
        AwakeWings(vm: vm, awake: store.awake, despierto: store.despierto, focus: store.focus)
    }
}

/// The closed notch's wings. Despierto on: a coffee cup on the left and the time left on the right
/// («1:54»); «hasta que lo apague» keeps the bird on the right. Otherwise the bird, asleep.
struct AwakeWings: View {
    @ObservedObject var vm: NotchViewModel
    @ObservedObject var awake: AwakeManager
    @ObservedObject var despierto: DespiertoModel
    @ObservedObject var focus: FocusTimer

    private var on: Bool { awake.isOn || despierto.isAwake }
    /// «1:54» left: Despierto's break if it is on, else the screen-awake time.
    private var timeLeft: String? {
        if despierto.isAwake {
            guard let r = despierto.remaining else { return nil }
            let m = Int((r / 60).rounded(.up)); return String(format: "%d:%02d", m / 60, m % 60)
        }
        return awake.until == nil ? nil : awake.clockLabel
    }

    var body: some View {
        HStack(spacing: 0) {
            ZStack {
                if on {
                    Image(systemName: "cup.and.saucer.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                        .transition(.opacity.combined(with: .scale(scale: 0.6)))
                }
            }
            .frame(width: vm.wing)
            .help("Despierto: el Mac no se dormirá")

            Spacer(minLength: vm.notchSize.width)

            ZStack {
                if on, timeLeft != nil {
                    TimelineView(.periodic(from: .now, by: 15)) { _ in
                        Text(timeLeft ?? "")
                            .font(.system(size: 14, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(.white.opacity(0.9))
                    }
                    .transition(.opacity)
                } else {
                    // Eyes open, following the pointer; they close only when it has been still a while.
                    BirdEyes(scale: 0.9, sleeping: vm.dozing && !(on || focus.isActive), look: vm.look, beak: vm.beak)
                }
            }
            .frame(width: vm.wing)
        }
        .frame(height: vm.notchSize.height)
        .animation(.easeOut(duration: 0.2), value: on)
    }
}

/// The focus time in a small black capsule beside the closed notch, in Doto's dot-matrix digits.
struct TimerCapsule: View {
    @ObservedObject var focus: FocusTimer
    /// Despierto is on too: a small cup before the time.
    var awake = false

    var body: some View {
        ZStack {
            Capsule().fill(Color.black)
            HStack(spacing: 6) {
                if awake {
                    Image(systemName: "cup.and.saucer.fill").font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                }
                Text(focus.label)
                .font(Theme.dots(17, .medium))
                .monospacedDigit()
                .foregroundStyle(Color.white.opacity(focus.state == .paused ? 0.45 : 0.82))
                .contentTransition(.numericText())
            }
        }
        .help(focus.state == .paused ? "Foco en pausa" : "Foco en marcha")
    }
}

