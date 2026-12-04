--!strict
-- ModuleScript: ReplicatedStorage/AsurasPath/Shared/EndingCredits
-- Concise credits for the crossing (batch 22), transcribed from the project's own record,
-- assets/CREDITS.md. Every third-party row there appears here with its source and licence, and
-- nothing here is absent there (tools/test_progression_runtime.py compares the two). Work made for
-- the project is credited as the record words it; no names are added that the record lacks.
local Credits = {}

export type Entry = { Work: string, By: string, License: string, Source: string }

Credits.Title = "ASURA'S PATH"
Credits.Closing = "Thank you for walking the path."

Credits.ThirdParty = table.freeze({
	{ Work = "Gothic Statue · the Sanctuary colossus", By = "Poly Haven", License = "CC0", Source = "https://polyhaven.com/a/gothic_statue" },
	{ Work = "Large Iron Gate · the Ascension Gateway", By = "Poly Haven", License = "CC0", Source = "https://polyhaven.com/a/large_iron_gate" },
	{ Work = "Dead Tree Trunk 02 · the sacred tree", By = "Poly Haven", License = "CC0", Source = "https://polyhaven.com/a/dead_tree_trunk_02" },
	{ Work = "Pine Roots", By = "Poly Haven", License = "CC0", Source = "https://polyhaven.com/a/pine_roots" },
	{ Work = "Rock Face 03 texture", By = "Poly Haven", License = "CC0", Source = "https://polyhaven.com/a/rock_face_03" },
	{ Work = "Qwantani Sunset (Pure Sky) · the title sky", By = "Poly Haven", License = "CC0", Source = "https://polyhaven.com/a/qwantani_sunset_puresky" },
	{ Work = "Bark Platanus texture", By = "Poly Haven", License = "CC0", Source = "https://polyhaven.com/a/bark_platanus" },
	{ Work = "Leaf Set 024 texture", By = "ambientCG", License = "CC0", Source = "https://ambientcg.com/view?id=LeafSet024" },
	{ Work = "Lion Statue - optimized · the Bellwood guardians", By = "nebulousflynn1 (Thomas Flynn)", License = "CC0-1.0", Source = "https://zenodo.org/records/10324226" },
	{ Work = "Löwe scan · the Bellwood guardians", By = "www.noe-3d.at", License = "CC0-1.0", Source = "https://sketchfab.com/3d-models/lowe-4522a4cdc1c14190bf1a8811fa27da32" },
	{ Work = "Skull - Realistic · the Frostmere ossuary skulls", By = "Paul Kotelevets and Tonatiuh de San Julián", License = "CC0-1.0", Source = "https://download.blender.org/demo/asset-bundles/human-base-meshes/human-base-meshes-bundle-v1.2.0.zip" },
	{ Work = "Stone 01", By = "Poly Haven", License = "CC0-1.0", Source = "https://polyhaven.com/a/stone_01" },
	{ Work = "Stone Fire Pit", By = "Poly Haven", License = "CC0-1.0", Source = "https://polyhaven.com/a/stone_fire_pit" },
	{ Work = "Brass Diya Lantern", By = "Poly Haven", License = "CC0-1.0", Source = "https://polyhaven.com/a/brass_diya_lantern" },
	{ Work = "Fantasy Ruins", By = "Ron Kapaun / 3TD Studios", License = "CC0-1.0", Source = "https://opengameart.org/content/3td-fantasy-ruins-pack" },
	{ Work = "Impact Sounds", By = "Kenney", License = "CC0-1.0", Source = "https://kenney.nl/assets/impact-sounds" },
	{ Work = "RPG Audio", By = "Kenney", License = "CC0-1.0", Source = "https://kenney.nl/assets/rpg-audio" },
	{ Work = "FastNoiseLite cliff profiles", By = "Jordan Peck and contributors", License = "MIT", Source = "https://github.com/Auburn/FastNoiseLite" },
	{ Work = "Effekseer speed easing", By = "Effekseer Project", License = "MIT", Source = "https://github.com/effekseer/Effekseer/blob/8b1e2969825638fb24682f3697610d8f37949d22/Dev/Editor/EffekseerCore/Utils/Math.cs" },
	{ Work = "Effekseer sample textures", By = "Effekseer Project / AndrewFM", License = "CC0-1.0", Source = "https://github.com/effekseer/Effekseer/tree/8b1e2969825638fb24682f3697610d8f37949d22/Release/Sample/01_AndrewFM01" },
	{ Work = "Heavy physical impact", By = "FFeller", License = "CC0-1.0", Source = "https://github.com/godotengine/godot-demo-projects/blob/b761b4cd5718a7118f2c95eb55f181d0a5f004f1/3d/ragdoll_physics/sounds/impact_big.LICENSE.md" },
	{ Work = "Light physical impact", By = "dorian.mastin", License = "CC0-1.0", Source = "https://github.com/godotengine/godot-demo-projects/blob/b761b4cd5718a7118f2c95eb55f181d0a5f004f1/3d/ragdoll_physics/sounds/impact_small.LICENSE.md" },
	{ Work = "Superpowers fantasy sound library", By = "Sparklin Labs / Pixel-boy", License = "CC0-1.0", Source = "https://github.com/sparklinlabs/superpowers-asset-packs" },
	{ Work = "Grass and cliff terrain (ambientCG Ground037, Rock023)", By = "ambientCG / Terrain3D", License = "CC0-1.0", Source = "https://github.com/TokisanGames/Terrain3D" },
	{ Work = "Rocky ground terrain", By = "BabylonJS", License = "Apache-2.0", Source = "https://github.com/BabylonJS/Babylon.js" },
	{ Work = "Han architecture models (0 A.D.)", By = "Wildfire Games", License = "CC-BY-SA-3.0", Source = "https://github.com/0ad/0ad" },
	{ Work = "Pine and boulder models", By = "HungryProton", License = "MIT", Source = "https://github.com/HungryProton/scatter" },
	{ Work = "Crag rock models", By = "Tokisan Games", License = "MIT", Source = "https://github.com/TokisanGames/Terrain3D/tree/dc9e6a6324f1e242e8e0f5a52fceb3fc57580c55/project/demo/assets/models" },
	{ Work = "Basalt terrain (material tester)", By = "Godot Engine contributors", License = "MIT", Source = "https://github.com/godotengine/godot-demo-projects/tree/b761b4cd5718a7118f2c95eb55f181d0a5f004f1/3d/material_testers" },
} :: { Entry })

-- Made for the project, in the record's own words (each phrase appears in CREDITS.md).
Credits.Project = table.freeze({
	"Veiled Ascetic: base sculpt generated by the creator",
	"Wind, bronze bell, droplets, bass impulse and bowed-harmonic drone were synthesized for this project",
	"Custom ember, ribbon, blood, smoke, ash, flame, shockwave, seal masks and six seamless charcoal sky faces",
})

-- Short display lines, one per entry: "Work — By · License".
function Credits.lines(): { string }
	local out: { string } = {}
	for _, entry in Credits.ThirdParty do
		table.insert(out, entry.Work .. " — " .. entry.By .. " · " .. entry.License)
	end
	for _, line in Credits.Project do
		table.insert(out, line)
	end
	return out
end

return table.freeze(Credits)
