#!/bin/bash
# Skarn jaw, heavy-lane job 2 (19 Dec): occlusion -> darkened diffuse -> normal bake -> upload files -> proof renders.
cd /c/Users/disha/AsurasPath
BL="/c/Program Files/Blender Foundation/Blender 5.3/blender.exe"; J=work/wyrm_v/jaw; R=$J/rig_cut3; OLD=work/boss_import/wyrm/rig/AzureWyrm_rig.blend
LIFT=C:/Users/disha/AsurasPath/work/boss_import/wyrm/upload/T_AzureWyrm_diffuse_lift95.png
mkdir -p $J/bake $J/upload $J/proof
"$BL" -b $R/AzureWyrm_rig.blend --python $J/mouth_occ.py -- $J/occ.json > $J/occ.log 2>&1; grep -E "OCC|Error|Trace" $J/occ.log
python $J/mouth_dark.py $J/occ.json work/boss_import/wyrm/upload/T_AzureWyrm_diffuse_lift95.png $J/upload/T_AzureWyrm_diffuse_lift95_mouth.png $J/proof/mouth_mask.png
DARK=C:/Users/disha/AsurasPath/$J/upload/T_AzureWyrm_diffuse_lift95_mouth.png
"$BL" -b $R/AzureWyrm_rig.blend --factory-startup --python tools/blender/boss_import/bake_normals.py -- work/boss_inputs/glb/Azure-Wyrm-Grimdark-PBR.glb $J/bake AzureWyrm work/boss_import/wyrm/beauty_focus.json > $J/bake/bake.log 2>&1; grep -E "BAKED|DONE|Error|Trace" $J/bake/bake.log
"$BL" -b $R/AzureWyrm_rig.blend --factory-startup --python tools/blender/boss_import/export_upload.py -- $J/upload AzureWyrm > $J/upload/export.log 2>&1; grep -E "EXPORT|MB|bytes|Error|Trace" $J/upload/export.log | head
for side in old new; do
  B=$OLD; D=$LIFT; [ $side = new ] && B=$R/AzureWyrm_rig.blend && D=$DARK
  JAW_DIFFUSE=$D "$BL" -b $B --python $J/swap_tex.py --python $J/range_render.py -- C:/Users/disha/AsurasPath/$J/proof $side 0,15,30,40 > $J/proof/range_$side.log 2>&1; grep -E "SWAP|RANGE|Error|Trace" $J/proof/range_$side.log
  JAW_DIFFUSE=$D WYRM_REVIEW_OUT=C:/Users/disha/AsurasPath/$J/proof/clips_$side WYRM_REVIEW_NOGROUND=1 WYRM_REVIEW_FOCUS=Head WYRM_REVIEW_SPAN=0.75 WYRM_REVIEW_RES=720 WYRM_REVIEW_VIEWS=q1,side \
    WYRM_REVIEW_TIMES='{"Strike":[0.433],"DescendingThunder":[1.2]}' "$BL" -b $B --python $J/swap_tex.py --python tools/animation/wyrm/wyrm_review.py -- Strike,DescendingThunder > $J/proof/clips_$side.log 2>&1; grep -E "SWAP|WYRM_REVIEW|Error|Trace" $J/proof/clips_$side.log
done
"$BL" -b $R/AzureWyrm_rig.blend --python tools/animation/wu/wu_rest.py -- $J/rest_new.json > $J/rest.log 2>&1; ls -la $J/rest_new.json
"$BL" -b $R/AzureWyrm_rig.blend --python $J/jaw_inspect.py -- C:/Users/disha/AsurasPath/$J/inspect_new > $J/inspect_new.log 2>&1; grep -E "Error|Trace" $J/inspect_new.log
echo "JAWJOB DONE $(date +%H:%M:%S)"
