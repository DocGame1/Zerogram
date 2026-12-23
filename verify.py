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
    return {p.name:p.read_bytes() for p in folder.glob('*.swift')}
assert apply()==apply()
print('35 settings checked, repeatable patch')
