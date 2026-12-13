require "garnet-scene-data/runtime"

module Garnet::Examples::Tideweave::GameFiles
  # A shipped player reads the files beside the executable or in the app's
  # Resources directory. A standalone development binary can live anywhere.
  ROOT = begin
    dir = Garnet::SceneData::LoaderPlugin.resolve_project_dir
    dir && File.file?(File.join(dir, "scenes/archipelago.json")) ? dir : __DIR__
  end

  # Register document IDs from their small sidecars and media by filename.
  # Keep the large payloads, including inland scenes, out of the startup path.
  def self.catalog(root : String = ROOT)
    assets = [] of Garnet::Content::Asset
    %w[scenes materials data animations].each do |folder|
      Dir.glob(Path[root, folder, "**", "*.garnet.json"]).sort!.each do |file|
        metadata = JSON.parse(File.read(file))
        guid = metadata["guid"].as_s
        id = metadata["id"]?.try(&.as_s) || guid
        rel = Path.new(file).relative_to(root).to_posix.to_s.rchop(".garnet.json")
        assets << Garnet::Content::Asset.new(id, rel, kind: metadata["kind"].as_s, guid: guid)
      end
    end
    media = File.join(root, "assets")
    Dir.glob(Path[media, "**", "*"]).sort!.each do |file|
      rel = Path.new(file).relative_to(media).to_posix.to_s
      kind = case File.extname(rel).downcase
             when ".glb", ".gltf" then "model"
             when ".png", ".jpg", ".jpeg", ".bmp", ".tga"
               rel.starts_with?("luts/") || File.basename(rel).downcase.includes?("lut") ? "lut" : "texture"
             else next
             end
      assets << Garnet::Content::Asset.new(rel, "assets/#{rel}", kind: kind)
    end
    Garnet::SceneData::RuntimeCatalog.new(root, Garnet::Content::Manifest.new(assets))
  end
end
