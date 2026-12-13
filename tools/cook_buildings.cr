# Bake the coastal building palettes without changing the source GLBs or
# the shared PNGs used by the editor. Run from this directory with
# crystal run --release tools/cook_buildings.cr -- metal desktop
require "garnet-graphics-stb"
require "garnet-model-gltf"
require "digest/sha256"
require "uri"
require "file_utils"

private alias G = Garnet::Graphics
private alias C = Garnet::Content
private ROOT   = File.expand_path("..", __DIR__)
private ASSETS = File.join(ROOT, "assets/buildings")

# A packed image is addressed by the original bytes. When an artist saves
# a new version its key changes, so the game falls back to that new source.
private record MapSource, source : C::Source, role : Symbol, limit : Int32 do
  def cook(target, id)
    format = if target == "metal"
               role == :color ? G::TextureFormat::ASTC6x6 : G::TextureFormat::ASTC4x4
             else
               G::TextureFormat::BC7
             end
    version = G::TextureCompressor.version || raise "Building textures require basisu"
    key = Digest::SHA256.hexdigest("#{format}/#{limit}/#{role}/#{version}/#{id}")[0, 40]
    file = File.join(ROOT, ".garnet/building-textures", "#{key}.ktx2")
    unless File.file?(file)
      decoder = G::STBDecoder.new(color_space: role == :color ? G::ColorSpace::SRGB : G::ColorSpace::Linear)
      image = source.open { |io| decoder.decode(io) }.downscale(limit, normal_map: role == :normal)
      data = G::TextureCompressor.compress(image, format, mipmaps: true)
      FileUtils.mkdir_p(File.dirname(file))
      temp = "#{file}.#{Process.pid}"
      File.open(temp, "wb") { |io| G::KTX2.write(io, data, supercompression: :none) }
      File.rename(temp, file)
    end
    File.open(file, &.getb_to_end)
  end
end

private def roles(document)
  roles = {} of Int32 => Symbol
  document["materials"]?.try &.as_a.each do |material|
    pbr = material["pbrMetallicRoughness"]?
    { {pbr.try(&.["baseColorTexture"]?), :color}, {material["normalTexture"]?, :normal},
     {pbr.try(&.["metallicRoughnessTexture"]?), :data}, {material["occlusionTexture"]?, :data},
     {material["emissiveTexture"]?, :color} }.each do |input, role|
      next unless input
      index = document["textures"][input["index"].as_i]["source"].as_i
      roles[index] = role
    end
  end
  roles
end

private def collect(file, sources, seen)
  glb = C::FileSource.new(file)
  document, base = File.open(file) do |io|
    io.seek(12)
    size = io.read_bytes(UInt32, IO::ByteFormat::LittleEndian)
    io.skip(4)
    {JSON.parse(io.read_string(size)), io.pos + 8}
  end
  uris = {} of Int32 => String
  roles(document).each do |index, role|
    image = document["images"][index]
    map = if uri = image["uri"]?
            path = File.expand_path(URI.decode(uri.as_s), File.dirname(file))
            if key = seen[{path, role}]?
              uris[index] = key
              next
            end
            MapSource.new(C::FileSource.new(path), role, 768)
          else
            view = document["bufferViews"][image["bufferView"].as_i]
            offset = base + (view["byteOffset"]?.try(&.as_i64) || 0_i64)
            source = C::FileSliceSource.new(glb, offset, view["byteLength"].as_i64)
            MapSource.new(source, role, 384)
          end
    id = map.source.open { |io| Digest::SHA256.hexdigest(io) }
    key = "#{id}.ktx2"
    uris[index] = key
    seen[{path, role}] = key if path
    if previous = sources[id]?
      raise "Image used as #{previous.role} and #{role} in #{file}" if previous.role != role
      next if previous.limit >= map.limit
    end
    sources[id] = map
  end
  raise "Unresolved images in #{file}" unless uris.size == (document["images"]?.try(&.as_a.size) || 0)
  uris
end

targets = ARGV.empty? ? %w[metal desktop] : ARGV
abort "Expected metal or desktop" unless targets.all? { |target| %w[metal desktop].includes?(target) }
sources = {} of String => MapSource
seen = {} of Tuple(String, Symbol) => String
files = Dir.glob(File.join(ASSETS, "**/*.glb")).sort!.map do |file|
  Path.new(file).relative_to(ASSETS).to_posix.to_s
end
# Both GPU targets use the same meshes and image keys. Partition by
# project-relative name so adding a prop does not repack every model.
files.group_by { |name| Digest::SHA256.hexdigest(name)[0].to_i(16) // 2 }.each do |part, names|
  path = File.join(ASSETS, "stream", "geometry", "district-#{part}.pak")
  C::Pak::Writer.open(path) do |writer|
    names.each do |name|
      file = File.join(ASSETS, name)
      uris = collect(file, sources, seen)
      packed = Garnet::GLTF::Cooker.relink_images(File.open(file, &.getb_to_end), uris)
      writer.add(name, packed)
    end
  end
  C::Pak.open(path, &.verify!)
  STDERR.puts "Verified #{path} (#{names.size} models, #{File.size(path).humanize_bytes})"
end
STDERR.puts "Cooking #{sources.size} distinct building images"
targets.each do |target|
  # Keep pack sizes small enough to replace independently.
  sources.keys.sort!.group_by { |id| id[0].to_i(16) // 4 }.each do |part, ids|
    path = File.join(ASSETS, "stream", target, "district-#{part}.pak")
    C::Pak::Writer.open(path, compression: :none) do |writer|
      ids.each_with_index do |id, i|
        STDERR.puts "#{target} pack #{part}: #{i}/#{ids.size}" if i % 10 == 0
        writer.add("#{id}.ktx2", sources[id].cook(target, id))
      end
    end
    C::Pak.open(path, &.verify!)
    STDERR.puts "Verified #{path} (#{File.size(path).humanize_bytes})"
  end
end
