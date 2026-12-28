import sys,pathlib,shutil,json
root=pathlib.Path(sys.argv[1])
if json.loads((root/'versions.json').read_text())['app']!='13.5.1': raise SystemExit('Expected Swiftgram 13.5.1')
base=root/'submodules/TelegramUI/Components/PeerInfo/ProfileScreen/Sources/Settings/'
views=base/'SettingsRowViews.swift'
actions=base/'SettingsRowActions.swift'
def change(s,anchor,extra):
    if extra in s: return s
    if s.count(anchor)!=1: raise ValueError(anchor)
    return s.replace(anchor,anchor+'\n'+extra)
v=change(views.read_text(),'enum SettingsRowAction {','    case zeroStudio')
v=change(v,'                case .appearance:', '''                    if #available(iOS 15.0, *) {
                        cardRows.append(actionRow("zeroStudio", title: "ZEROgram", image: PresentationResourcesSettings.appearance, action: .zeroStudio))
                    }''')
a=change(change(actions.read_text(),'import UIKit','import SwiftUI'),'        switch action {','''        case .zeroStudio:
            if #available(iOS 15.0, *) {
                self.present(UIHostingController(rootView: ZeroSettings()), animated: true, completion: nil)
            }''')
views.write_text(v)
actions.write_text(a)
shutil.copyfile(pathlib.Path(__file__).with_name('ZeroStudio.swift'),base/'ZeroStudio.swift')
shutil.copyfile(pathlib.Path(__file__).with_name('ZeroSettings.swift'),base/'ZeroSettings.swift')

# Keep upstream Bazel labels and executable names stable.
build = root / 'Telegram/BUILD'
original = build.read_text()
anchor = 'name = "TelegramInfoPlist",'
if original.count(anchor) != 1:
    raise ValueError('Expected one TelegramInfoPlist')
start = original.index(anchor)
end = original.index('\n)', start)
fragment = original[start:end]
updated = fragment.replace('<string>Swiftgram</string>', '<string>Zerogram</string>')
if updated.count('<string>Zerogram</string>') != 2:
    raise ValueError('Unexpected Swiftgram display name')
if updated != fragment:
    build.write_text(original[:start] + updated + original[end:])

# Swiftgram's Make.py only accepts --disableExtensions for generateProject.
# The build target exposes this switch directly as a Bazel bool_flag.
rc = root / '.bazelrc'
setting = 'build --//Telegram:disableExtensions'
if 'name = "disableExtensions",' not in original:
    raise ValueError('Missing Telegram extension flag')
if setting not in rc.read_text().splitlines():
    with rc.open('a') as output:
        output.write('\n' + setting + '\n')
