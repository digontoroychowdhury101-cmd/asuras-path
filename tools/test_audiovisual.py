"""Run the actual Phase 5 presentation modules under deterministic engine fakes; check the imported models' file.
python3 tools/test_audiovisual.py
"""
from pathlib import Path
import json
import re
import subprocess
import xml.etree.ElementTree as ET

ROOT=Path(__file__).resolve().parents[1]
modules=('PresentationAssets','EnvironmentProfiles','EffectsPreference','EffectEasing','LandmarkLayout','SpatialAudio','ArenaAsh','CombatSurfaces','CombatVfx','EnvironmentController','PlaybackScale','BladeSmear','WeaponTrails','PbrAssets')
chunks=[]
for name in modules:
    folder='shared' if name in modules[:5] else 'server/Services' if name=='PbrAssets' else 'client/Controllers'
    source=(ROOT/'src'/folder/(name+'.luau')).read_text()
    chunks.append(f'registry["{name}"] = (function()\n{source}\nend)()')
harness=(ROOT/'tools/test_audiovisual.luau').read_text().replace('-- MODULES_INSERT','\n'.join(chunks))
output=ROOT/'work/test_audiovisual.generated.luau';output.parent.mkdir(exist_ok=True);output.write_text(harness)
subprocess.run([str(ROOT/'work/bin/luau/luau'),str(output)],cwd=ROOT,check=True)
audio_registry = json.loads((ROOT / 'assets/OVERWORLD_AUDIO_UPLOADED.json').read_text())['audio']
landmark_audio = [asset for asset in audio_registry.values() if 'cueKey' in asset]
assert len(landmark_audio) == len({asset['cueKey'] for asset in landmark_audio}) == 33
assert len({asset['assetId'] for asset in landmark_audio}) == 33
presentation_source = (ROOT / 'src/shared/PresentationAssets.luau').read_text()
audio_source = presentation_source.split('Assets.Audio = {', 1)[1].split('Assets.Textures = {', 1)[0]
for asset in landmark_audio:
    key, asset_id = asset['cueKey'], asset['assetId']
    assert re.fullmatch(r'rbxassetid://[1-9][0-9]+', asset_id), key
    assert re.fullmatch(r'[a-f0-9]{64}', asset['sha256']), key
    entry = re.search(rf'(?m)^\s*{re.escape(key)}\s*=\s*"([^"]+)"', audio_source)
    if asset['moderationState'] == 'Approved':
        assert entry and entry.group(1) == asset_id, key
    else:
        assert entry is None, key
library=ROOT/'assets/models/AsuraAssets_Phase5.rbxmx'
assert library.exists(),f'{library} is missing: nothing would check the imported models'
imported=ET.parse(library).getroot();mesh_count=0;names=set()
folder=imported.find('Item')
for model in folder.findall('Item'):
    name=model.findtext('Properties/string[@name="Name"]')
    assert name not in names,f'Duplicate imported template: {name}'
    names.add(name)
    for part in model.iter('Item'):
        if part.get('class')!='MeshPart':continue
        mesh_count+=1
        assert part.findtext('Properties/Content[@name="MeshId"]/url') or part.findtext('Properties/Content[@name="MeshContent"]/uri'),name
        assert part.findtext('Properties/token[@name="RenderFidelity"]') in ('0','1'),name
        surface=next((s for s in part.findall('Item') if s.get('class')=='SurfaceAppearance'), None)
        if surface is not None:
            for key in ('ColorMap','NormalMap','RoughnessMap','MetalnessMap'):
                assert surface.findtext(f'Properties/Content[@name="{key}"]/url') or surface.findtext(f'Properties/Content[@name="{key}Content"]/uri'),f'{name}: {key}'
print(f'PASS: {len(names)} imported templates, {mesh_count} complete PBR MeshParts; saved Automatic fidelity')
