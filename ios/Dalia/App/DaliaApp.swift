import SwiftUI

// Временная проверка инструментов сборки (заменяется полным приложением).
@main
struct DaliaApp: App {
    var body: some Scene {
        WindowGroup {
            Text("Dália").font(.largeTitle).padding(24).modifier(ProbeGlass())
        }
    }
}

struct ProbeGlass: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer {
                content.glassEffect(.regular.tint(Palette.mint.opacity(0.3)).interactive(), in: .rect(cornerRadius: 24))
            }
        } else {
            content.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
        }
    }
}
