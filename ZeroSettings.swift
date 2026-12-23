import SwiftUI
import SGSimpleSettings

@available(iOS 15.0, *)
struct ZeroSettings: View {
    @State private var query = ""
    @State private var studio = false
    @Environment(\.dismiss) private var dismiss
    private typealias Flag = ReferenceWritableKeyPath<SGSimpleSettings, Bool>
    private let groups: [(String, [(String, Flag)])] = [
        ("Сообщения", [
            ("Секунды во времени", \.secondsInMessages),
            ("Панель форматирования", \.inputToolbar),
            ("Отправлять по Return", \.sendWithReturnKey),
            ("Скрыть кнопку записи", \.hideRecordingButton),
            ("Кнопка перевода", \.quickTranslateButton),
            ("Скрывать реакции", \.hideReactions),
            ("Без эффекта удаления", \.disableSnapDeletionEffect),
            ("Время на стикерах", \.stickerTimestamp),
            ("Сначала вкладка эмодзи", \.forceEmojiTab),
            ("Стандартные эмодзи выше своих", \.defaultEmojisFirst)
        ]),
        ("Чаты и панели", [
            ("Компактный список чатов", \.compactChatList),
            ("Запоминать последнюю папку", \.rememberLastFolder),
            ("Короткие названия папок", \.compactFolderNames),
            ("Подписи вкладок", \.showTabNames),
            ("Широкая панель", \.wideTabBar),
            ("Поиск в панели", \.tabBarSearchEnabled),
            ("Скрыть новости", \.hideNewsTab),
            ("Запретить удаление свайпом", \.disableDeleteChatSwipeOption)
        ]),
        ("Каналы и темы", [
            ("Широкие посты", \.wideChannelPosts),
            ("Скрыть нижнюю кнопку канала", \.hideChannelBottomButton),
            ("Без перехода к следующему каналу", \.disableScrollToNextChannel),
            ("Без перехода к следующей теме", \.disableScrollToNextTopic)
        ]),
        ("Профиль и приватность", [
            ("Скрыть номер в настройках", \.hidePhoneInSettings),
            ("Показывать ID профиля", \.showProfileId),
            ("Показывать дата-центр", \.showDC),
            ("Скрыть истории", \.hideStories),
            ("Спрашивать перед просмотром истории", \.warnOnStoriesOpen),
            ("Отключить камеру историй по свайпу", \.disableSwipeToRecordStory)
        ]),
        ("Медиа и звонки", [
            ("Подтверждать исходящие звонки", \.confirmCalls),
            ("Кружки с задней камеры", \.startTelescopeWithRearCam),
            ("Встроенный микрофон", \.forceBuiltInMic),
            ("Без предпросмотра камеры в галерее", \.disableGalleryCameraPreview),
            ("Системное меню «Поделиться»", \.forceSystemSharing)
        ])
    ]
    private func matches(_ title: String) -> Bool {
        query.isEmpty || title.localizedCaseInsensitiveContains(query)
    }
    private func section(_ i: Int) -> some View {
        let (title, flags) = groups[i]
        let rows = flags.filter { matches(title) || matches($0.0) }
        return Group {
            if !rows.isEmpty {
                Section(header: Text(title)) {
                    ForEach(rows, id: \.0) { row in
                        ZeroFlag(title: row.0, key: row.1)
                    }
                }
            }
        }
    }
    var body: some View {
        NavigationView {
            List {
                if matches("Студия оформления темы пресеты OLED") {
                    Section {
                        Button { studio = true } label: {
                            Label("Студия оформления", systemImage: "paintpalette.fill")
                        }
                    } footer: {
                        Text("Темы пока доступны для предпросмотра. Настройки ниже меняют параметры Swiftgram на этом устройстве. Часть изменений видна после перезапуска.")
                    }
                }
                if matches("Размер стикеров") || matches("Насыщенность имён") {
                    Section(header: Text("Оформление")) {
                        if matches("Размер стикеров") {
                            ZeroScale(title: "Размер стикеров", key: \.stickerSize, range: 70...140)
                        }
                        if matches("Насыщенность имён") {
                            ZeroScale(title: "Насыщенность имён", key: \.accountColorsSaturation, range: 0...100)
                        }
                    }
                }
                ForEach(groups.indices, id: \.self) { i in section(i) }
            }
            .searchable(text: $query, prompt: "Поиск по настройкам")
            .navigationTitle("ZEROgram")
            .toolbar { Button("Готово") { dismiss() } }
            .sheet(isPresented: $studio) { ZeroStudio() }
        }
        .navigationViewStyle(.stack)
        .preferredColorScheme(.dark)
        .tint(Color(red: 0.72, green: 0.52, blue: 1))
    }
}

@available(iOS 15.0, *)
private struct ZeroFlag: View {
    let title: String
    let key: ReferenceWritableKeyPath<SGSimpleSettings, Bool>
    @State private var value: Bool
    init(title: String, key: ReferenceWritableKeyPath<SGSimpleSettings, Bool>) {
        self.title = title
        self.key = key
        _value = State(initialValue: SGSimpleSettings.shared[keyPath: key])
    }
    var body: some View {
        Toggle(title, isOn: Binding(get: { value }, set: {
            value = $0
            SGSimpleSettings.shared[keyPath: key] = $0
        }))
    }
}

@available(iOS 15.0, *)
private struct ZeroScale: View {
    let title: String
    let key: ReferenceWritableKeyPath<SGSimpleSettings, Int32>
    let range: ClosedRange<Double>
    @State private var value: Double
    init(title: String, key: ReferenceWritableKeyPath<SGSimpleSettings, Int32>, range: ClosedRange<Double>) {
        self.title = title
        self.key = key
        self.range = range
        _value = State(initialValue: Double(SGSimpleSettings.shared[keyPath: key]))
    }
    var body: some View {
        VStack {
            HStack { Text(title); Spacer(); Text("\(Int(value)) %").foregroundColor(.secondary) }
            Slider(value: Binding(get: { value }, set: {
                value = $0
                SGSimpleSettings.shared[keyPath: key] = Int32($0)
            }), in: range, step: 5).accessibilityLabel(title)
        }
    }
}
