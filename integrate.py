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
