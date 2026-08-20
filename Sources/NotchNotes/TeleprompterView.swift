import AppKit
import SwiftUI

enum TeleprompterScroll {
    static func nextOffset(
        current: CGFloat,
        speed: CGFloat,
        elapsed: TimeInterval,
        maximum: CGFloat
    ) -> CGFloat {
        min(
            max(current, 0) + max(speed, 0) * max(elapsed, 0),
            max(maximum, 0)
        )
    }
}

struct TeleprompterView: View {
    let text: String
    let onClose: () -> Void

    @AppStorage("notchNotes.teleprompter.fontSize") private var fontSize = 32.0
    @AppStorage("notchNotes.teleprompter.speed") private var speed = 44.0
    @State private var isPlaying = false
    @State private var resetID = 0

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                TeleprompterTextView(
                    text: text,
                    fontSize: fontSize,
                    speed: speed,
                    isPlaying: $isPlaying,
                    resetID: resetID
                )

                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("先在笔记里粘贴口播文案")
                        .font(.system(size: 15))
                        .foregroundStyle(.white.opacity(0.28))
                        .allowsHitTesting(false)
                }
            }

            Rectangle()
                .fill(.white.opacity(0.045))
                .frame(height: 1)

            controls
                .frame(height: 42)
                .background(Color(red: 0.055, green: 0.055, blue: 0.065))
        }
        .onDisappear { isPlaying = false }
    }

    private var controls: some View {
        HStack(spacing: 4) {
            controlButton("square.and.pencil", help: "Back to editor", action: onClose)

            Divider().frame(height: 16).overlay(.white.opacity(0.08))

            controlButton("textformat.size.smaller", help: "Smaller text") {
                fontSize = max(22, fontSize - 2)
            }
            Text("\(Int(fontSize))")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.42))
                .frame(minWidth: 18)
            controlButton("textformat.size.larger", help: "Larger text") {
                fontSize = min(52, fontSize + 2)
            }

            Divider().frame(height: 16).overlay(.white.opacity(0.08))

            controlButton("tortoise", help: "Slower") {
                speed = max(12, speed - 8)
            }
            Text("\(Int(speed))")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.42))
                .frame(minWidth: 18)
            controlButton("hare", help: "Faster") {
                speed = min(120, speed + 8)
            }

            Spacer(minLength: 0)

            controlButton("backward.end.fill", help: "Back to start") {
                isPlaying = false
                resetID += 1
            }
            controlButton(
                isPlaying ? "pause.fill" : "play.fill",
                help: isPlaying ? "Pause" : "Start"
            ) {
                guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    return
                }
                isPlaying.toggle()
            }
        }
        .padding(.horizontal, 10)
    }

    private func controlButton(
        _ systemName: String,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .frame(width: 26, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(MarkdownToolbarButtonStyle())
        .help(help)
        .accessibilityLabel(help)
    }
}

private struct TeleprompterTextView: NSViewRepresentable {
    let text: String
    let fontSize: Double
    let speed: Double
    @Binding var isPlaying: Bool
    let resetID: Int

    func makeCoordinator() -> Coordinator {
        Coordinator(isPlaying: $isPlaying)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.scrollerStyle = .overlay

        let textView = NSTextView(frame: .zero)
        textView.drawsBackground = false
        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = false
        textView.isHorizontallyResizable = false
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        textView.textContainerInset = NSSize(width: 22, height: 56)
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.lineFragmentPadding = 0
        scrollView.documentView = textView

        context.coordinator.scrollView = scrollView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        let coordinator = context.coordinator
        coordinator.isPlaying = $isPlaying
        coordinator.speed = speed

        if coordinator.renderedText != text || coordinator.renderedFontSize != fontSize {
            coordinator.render(text: text, fontSize: fontSize)
        }

        if coordinator.resetID != resetID {
            coordinator.resetID = resetID
            coordinator.scrollToStart()
        }

        coordinator.setPlaying(isPlaying)
    }

    static func dismantleNSView(_ nsView: NSScrollView, coordinator: Coordinator) {
        coordinator.stop()
    }

    @MainActor
    final class Coordinator {
        weak var scrollView: NSScrollView?
        var isPlaying: Binding<Bool>
        var speed = 44.0
        var resetID = 0
        var renderedText = ""
        var renderedFontSize = 0.0

        private var timer: Timer?
        private var previousTick = ProcessInfo.processInfo.systemUptime

        init(isPlaying: Binding<Bool>) {
            self.isPlaying = isPlaying
        }

        func render(text: String, fontSize: Double) {
            guard let scrollView,
                  let textView = scrollView.documentView as? NSTextView,
                  let textContainer = textView.textContainer,
                  let layoutManager = textView.layoutManager else {
                return
            }

            let paragraphStyle = NSMutableParagraphStyle()
            paragraphStyle.alignment = .center
            paragraphStyle.lineSpacing = fontSize * 0.34
            paragraphStyle.paragraphSpacing = fontSize * 0.45
            textView.textStorage?.setAttributedString(
                NSAttributedString(
                    string: text,
                    attributes: [
                        .font: NSFont.systemFont(ofSize: fontSize, weight: .semibold),
                        .foregroundColor: NSColor.white.withAlphaComponent(0.94),
                        .paragraphStyle: paragraphStyle
                    ]
                )
            )

            let width = max(scrollView.contentSize.width, 1)
            textView.frame.size.width = width
            textContainer.containerSize = NSSize(
                width: max(width - textView.textContainerInset.width * 2, 1),
                height: .greatestFiniteMagnitude
            )
            layoutManager.ensureLayout(for: textContainer)
            let contentHeight = layoutManager.usedRect(for: textContainer).height
                + textView.textContainerInset.height * 2
            textView.frame.size.height = max(contentHeight, scrollView.contentSize.height)

            renderedText = text
            renderedFontSize = fontSize
            scrollToStart()
        }

        func setPlaying(_ shouldPlay: Bool) {
            guard shouldPlay else {
                stop()
                return
            }
            guard timer == nil else { return }

            previousTick = ProcessInfo.processInfo.systemUptime
            let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.tick()
                }
            }
            RunLoop.main.add(timer, forMode: .common)
            self.timer = timer
        }

        func stop() {
            timer?.invalidate()
            timer = nil
        }

        func scrollToStart() {
            guard let scrollView else { return }
            scrollView.contentView.scroll(to: .zero)
            scrollView.reflectScrolledClipView(scrollView.contentView)
        }

        private func tick() {
            guard let scrollView, let documentView = scrollView.documentView else {
                stop()
                return
            }

            let now = ProcessInfo.processInfo.systemUptime
            let maximum = max(documentView.frame.height - scrollView.contentSize.height, 0)
            let current = scrollView.contentView.bounds.origin.y
            let next = TeleprompterScroll.nextOffset(
                current: current,
                speed: speed,
                elapsed: now - previousTick,
                maximum: maximum
            )
            previousTick = now

            scrollView.contentView.scroll(to: NSPoint(x: 0, y: next))
            scrollView.reflectScrolledClipView(scrollView.contentView)

            if next >= maximum {
                stop()
                isPlaying.wrappedValue = false
            }
        }
    }
}
