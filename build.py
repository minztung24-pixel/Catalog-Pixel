from pathlib import Path
root=Path(__file__).resolve().parent
parts=['Core','Toast','Native','Integration','Prompt','Shop','Catalog','GearCards','Dupe','Menu','Hud','Finish']
source='\n'.join((root/'src'/f'{part}.luau').read_text(encoding='utf-8') for part in parts)
archive=root/'src/ToastTemplate.json'
value='[==['+archive.read_text(encoding='utf-8')+']==]' if archive.exists() else 'nil'
source=source.replace('-- NATIVE_TOAST_ARCHIVE','local archivedToast='+value)
(root/'client.lua').write_text(source,encoding='utf-8',newline='\n')
print(f'Built client.lua: {len(source.encode())} bytes')
