import SwiftUI
import UIKit

@available(iOS 15.0, *)
private enum ZTheme: String, CaseIterable {
    case zero = "ZERO", emperor = "Emperor", sakura = "Sakura", geass = "Geass", void = "Void", crystal = "Crystal", classic = "Classic", lelouch = "Lelouch", light = "Light", misa = "Misa", detective = "L"
    var palette: (Int, Int, Int, String) {
        switch self {
        case .zero: return (0x0c0418,0x9652eb,0x281642,"♚")
        case .emperor: return (0x000000,0x087dfa,0x292929,"♛")
        case .sakura: return (0xffedf4,0xe68bac,0xffffff,"❀")
        case .geass: return (0x101010,0xf33b36,0x282828,"⠿")
        case .void: return (0,0xffffff,0,"◦")
        case .crystal: return (0x104569,0xa0eaff,0x285583,"◇")
        case .classic: return (0xe2f3df,0x95d3ff,0xffffff,"✈")
        case .lelouch: return (0x2a092e,0xe9bc6c,0x541951,"♞")
        case .light: return (0xf4ead4,0x852d2b,0xfff8ea,"🍎")
        case .misa: return (0x190919,0xfa479e,0x40132c,"♡")
        case .detective: return (0xffffff,0x111111,0xf2f2f2,"𝕷")
        }
    }
    var day: Bool { [.classic,.sakura,.light,.detective].contains(self) }
    var ink: Color { day ? .black : .white }
    var accent: Color { Color(zeroHex: palette.1) }
    var font: Font.Design {
        switch self {
        case .light,.detective,.lelouch: return .serif
        case .geass,.zero: return .monospaced
        case .sakura,.misa: return .rounded
        default: return .default
        }
    }
    var radius: CGFloat {
        switch self {
        case .geass, .light: return 2
        case .zero,.lelouch: return 8
        case .sakura: return 40
        default: return 20
        }
    }
}

@available(iOS 15.0, *)
private extension Color {
    init(zeroHex n: Int) {
        self.init(red: Double(n >> 16)/255, green: Double((n >> 8) & 255)/255, blue: Double(n & 255)/255)
    }
}

@available(iOS 15.0, *)
private struct ZPreview: View {
    let t: ZTheme
    let list: Bool
    let size: Double
    let bold: Bool
    let seconds: Bool
    let oled: Bool
    let unlock: () -> Void
    private var bg: Color { oled && !t.day ? .black : Color(zeroHex: t.palette.0) }
    @ViewBuilder private func bubble(_ value: String, _ sent: Bool) -> some View {
        let fill = sent ? t.accent : Color(zeroHex: t.palette.2)
        let circle = t == .sakura && value.count <= 5
        let white = t == .emperor || t == .zero || t == .light || t == .detective
        HStack {
            if sent { Spacer(minLength: 28) }
            VStack(alignment: sent ? .trailing : .leading, spacing: 3) {
                Text(value).font(.system(size: CGFloat(size), weight: sent && bold ? .bold : .regular, design: t.font))
                    .foregroundColor((!sent || t == .void || t == .crystal) ? t.ink : (white ? Color.white : Color.black))
                    .padding(.horizontal, t == .void ? 0 : 13).padding(.vertical, 9)
                    .frame(minWidth: circle ? 80 : nil, minHeight: circle ? 80 : nil)
                    .background(t == .void ? Color.clear : t == .crystal ? Color.white.opacity(0.19) : fill)
                    .clipShape(RoundedRectangle(cornerRadius: t.radius))
                    .overlay(RoundedRectangle(cornerRadius: t.radius).stroke(t.accent.opacity([.zero,.lelouch,.misa,.crystal].contains(t) ? 0.6 : 0), lineWidth: 1))
                Text((seconds ? "17:45:12" : "17:45") + (sent ? " ✓✓" : "")).font(.caption2).opacity(0.75)
            }
            if !sent { Spacer(minLength: 28) }
        }
    }
    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Button(action: unlock) { Text(t.palette.3).font(.title2).frame(width: 44,height: 44) }.buttonStyle(.plain)
                Text(list ? "Чаты" : "Анна").font(.system(size: 21,weight: .bold,design: t.font))
                Spacer()
                Image(systemName: list ? "magnifyingglass" : "phone")
            }
            if list {
                ForEach(["Анна","Шахматы","日本語","Избранное"], id: \.self) { name in
                    HStack {
                        Text(String(name.prefix(1))).frame(width: 38,height: 38).background(t.accent.opacity(0.23)).clipShape(RoundedRectangle(cornerRadius: t == .geass ? 3 : 19))
                        VStack(alignment: .leading) {
                            Text(name).bold()
                            Text(name == "Анна" ? "Уже иду" : name == "Шахматы" ? "Твой ход" : name == "日本語" ? "Genki · урок 2" : "Заметки").font(.caption).opacity(0.75)
                        }
                        Spacer()
                        if name == "Анна" { Image(systemName: "pin.fill") }
                    }.padding(5).background(t == .crystal ? Color.white.opacity(0.15) : Color.clear).cornerRadius(t.radius)
                }
            } else {
                bubble("Где?", false)
                bubble("Тут", true)
                bubble("Уже иду", false)
                HStack { Image(systemName: "plus"); Text("Сообщение").opacity(0.7); Spacer(); Image(systemName: "mic") }
                    .padding(10).overlay(Capsule().stroke(t.ink.opacity(0.3)))
            }
        }.font(.system(size: 16, design: t.font)).padding(14).foregroundColor(t.ink)
        .background(LinearGradient(colors: [bg,t == .crystal ? Color(zeroHex: 0x277985) : bg], startPoint: .top, endPoint: .bottom))
        .cornerRadius(22)
    }
}

@available(iOS 15.0, *)
struct ZeroStudio: View {
    @AppStorage("zg.theme") private var theme = "ZERO"
    @AppStorage("zg.L") private var unlocked = false
    @AppStorage("zg.font") private var size = 17.0
    @AppStorage("zg.bold") private var bold = false
    @AppStorage("zg.seconds") private var seconds = false
    @AppStorage("zg.oled") private var oled = false
    @State private var list = false
    @State private var taps = 0
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        let t = ZTheme(rawValue: theme) ?? .zero
        ScrollView {
            VStack(alignment: .leading,spacing: 16) {
                HStack {
                    Text("ZEROgram").font(.title.bold())
                    Spacer()
                    Button("Готово") { dismiss() }
                }
                Text("Предпросмотр · только в студии").foregroundColor(.secondary)
                Picker("Экран", selection: $list) {
                    Text("Диалог").tag(false)
                    Text("Чаты").tag(true)
                }.pickerStyle(.segmented)
                ZPreview(t: t,list: list,size: size,bold: bold,seconds: seconds,oled: oled) {
                    guard t == .light || t == .detective else { return }
                    taps += 1
                    if taps == 5 {
                        unlocked = true
                        theme = t == .light ? "L" : "Light"
                        taps = 0
                    }
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 94))]) {
                    ForEach(ZTheme.allCases, id: \.rawValue) { item in
                        Button {
                            theme = item.rawValue
                            taps = 0
                        } label: {
                            VStack {
                                Text(item.palette.3).font(.title2)
                                Text(item == .emperor ? "Imperior" : item == .light ? "Kira" : item.rawValue).font(.subheadline)
                            }.frame(maxWidth: .infinity,minHeight: 72)
                                .foregroundColor(item.ink).background(Color(zeroHex: item.palette.0))
                                .cornerRadius(14).overlay(RoundedRectangle(cornerRadius: 14).stroke(t == item ? Color.purple : Color.gray.opacity(0.4),lineWidth: t == item ? 3 : 1))
                        }.buttonStyle(.plain)
                    }
                }
                VStack(alignment: .leading,spacing: 14) {
                    Text("Размер текста · \(Int(size))")
                    Slider(value: $size,in: 13...23,step: 1)
                    Toggle("Жирный исходящий текст",isOn: $bold)
                    Toggle("Секунды во времени",isOn: $seconds)
                    Toggle("OLED для тёмных тем",isOn: $oled)
                    Button("Сбросить оформление") {
                        size = 17; theme = "ZERO"; bold = false; seconds = false; oled = false; taps = 0
                    }
                }.padding().background(Color.white.opacity(0.07)).cornerRadius(18)
                Text("Демо на примере переписки. Выбор сохраняется на устройстве и пока действует только в студии.").font(.footnote).foregroundColor(.secondary)
            }.padding()
        }.background(Color.black.ignoresSafeArea()).preferredColorScheme(.dark).tint(Color(zeroHex: 0xba89ff))
    }
}

@available(iOS 15.0, *)
func zeroStudioController() -> UIViewController {
    return UIHostingController(rootView: ZeroStudio())
}
