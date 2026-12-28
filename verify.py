import re, sys, pathlib, subprocess
root = pathlib.Path(sys.argv[1])
src = root/'Swiftgram/SGSimpleSettings/Sources/SimpleSettings.swift'
source = re.sub(r'/\*.*?\*/', '', src.read_text(), flags=re.S)
settings = pathlib.Path('ZeroSettings.swift').read_text()
keys = re.findall(r'\\\.(\w+)\)', settings.split('private func matches')[0])
keys.remove('dismiss')
scales = re.findall(r'key: \\\.(\w+), range:', settings)
assert len(keys)==len(set(keys))==33 and len(scales)==2
for key in keys+scales:
    kind = 'Bool' if key in keys else 'Int32'
    assert 'public var '+key+': '+kind in source, key
base = root/'submodules/TelegramUI/Components/PeerInfo/ProfileScreen'
assert '"Sources/**/*.swift"' in (base/'BUILD').read_text()
folder = base/'Sources/Settings'
def apply():
    subprocess.run([sys.executable,'integrate.py',str(root)],check=True)
    return {str(p.relative_to(root)):p.read_bytes() for p in [*folder.glob('*.swift'), root/'Telegram/BUILD', root/'.bazelrc']}
assert apply()==apply()
print('35 settings checked, repeatable patch')

# Isolated UI type check on macOS before the much longer Bazel build.
if sys.platform == 'darwin':
    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        stub = pathlib.Path(tmp)/'Simple.swift'
        stub.write_text('public class SGSimpleSettings {\npublic static let shared = SGSimpleSettings()\n'
                        + ''.join('public var '+k+': Bool = false\n' for k in keys)
                        + ''.join('public var '+k+': Int32 = 100\n' for k in scales)+'}\n')
        sdk = subprocess.check_output(['xcrun','--sdk','iphonesimulator','--show-sdk-path'],text=True).strip()
        swift = ['xcrun','swiftc','-sdk',sdk,'-target','arm64-apple-ios16.0-simulator','-swift-version','5']
        subprocess.run(swift+['-emit-module','-module-name','SGSimpleSettings',str(stub),'-o',tmp+'/SGSimpleSettings.swiftmodule'],check=True)
        subprocess.run(swift+['-typecheck','-I',tmp,'ZeroStudio.swift','ZeroSettings.swift'],check=True)
