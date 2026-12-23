import SwiftUI
@main struct StudioPreview: App {
    @State private var show = true
    var body: some Scene {
        WindowGroup {
            ZHome(show: $show)
        }
    }
}
struct ZHome: View {
    @Binding var show: Bool
    var body: some View {
        VStack(spacing: 24) {
            Text("ZEROgram").font(.largeTitle.bold())
            Button("Открыть студию") { show = true }.buttonStyle(.borderedProminent)
        }.preferredColorScheme(.dark).tint(.purple).fullScreenCover(isPresented: $show) { ZeroStudio() }
    }
}
