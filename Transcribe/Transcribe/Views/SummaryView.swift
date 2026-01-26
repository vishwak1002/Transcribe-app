//
//  SummaryView.swift
//  Transcribe
//
//  Created by Karnati Vishwasai on 26/01/26.
//



// 4. The UI Components
struct SummaryView: View {
    @ObservedObject var manager: OverlayManager
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("AI Insight", systemImage: "sparkles")
                    .font(.system(size: 12, weight: .bold))
                Spacer()
                Button(action: { NSApp.keyWindow?.orderOut(nil) }) {
                    Image(systemName: "xmark").font(.system(size: 10, weight: .bold))
                }.buttonStyle(.plain)
            }
            
            if manager.isLoading {
                ShimmerLines()
            } else if let error = manager.errorMessage {
                Text(error).foregroundColor(.red).font(.callout)
            } else {
                Text(manager.summary)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding()
        .background(VisualEffectView().clipShape(RoundedRectangle(cornerRadius: 16)))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.1), lineWidth: 1))
        .frame(width: 400)
    }
}

struct ShimmerLines: View {
    @State private var opacity = 0.3
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(0..<3) { i in
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.gray.opacity(opacity))
                    .frame(height: 12)
                    .frame(width: i == 2 ? 200 : nil)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                opacity = 0.6
            }
        }
    }
}

struct VisualEffectView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}