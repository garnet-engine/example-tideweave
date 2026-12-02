# Stages Tideweave's imported assets for a build target: every tracked
# asset's artifact (BC7 or ASTC KTX2 for textures) under its asset path,
# plus `manifest.json`, without sources, sidecars or the artifact cache.
#
# Usage: crystal run tools/stage_assets.cr -- DESTINATION [PLATFORM...]
#
# PLATFORM names the target's settings overrides, for example
# `desktop gl` (BC7) or `desktop metal` (ASTC). This is the staging step a
# `garnet bundle` that ships imported artifacts runs.
require "garnet-graphics-stb"
require "garnet-model-gltf"

destination = ARGV[0]? || abort "Usage: stage_assets DESTINATION [PLATFORM...]"
root = File.expand_path("..", __DIR__)
database = Garnet::Content::AssetDatabase.new(root, platforms: ARGV[1..])
database.register_defaults
database.scan
manifest = database.stage(destination)
File.write(File.join(destination, "manifest.json"), manifest.to_json)
compressed = manifest.assets.count do |asset|
  path = File.join(destination, asset.path)
  prefix = Bytes.new(12)
  File.open(path, &.read(prefix))
  asset.kind == "texture" && Garnet::Graphics::KTX2.match?(prefix)
end
puts "Staged #{manifest.assets.size} assets (#{compressed} compressed textures) to #{destination}"
