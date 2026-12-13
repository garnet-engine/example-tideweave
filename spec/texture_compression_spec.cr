require "spec"
require "uri"
require "random/secure"
require "file_utils"
require "garnet-graphics-stb"

private alias G = Garnet::Graphics
private ROOT = File.expand_path("..", __DIR__)

# Peak signal-to-noise ratio of *actual* against *expected* RGBA8 images,
# with color weighted by alpha (when *weighted*) so invisible texels don't
# count. Normal maps store height in alpha, so they compare unweighted.
private def psnr(expected : G::Image, actual : G::Image, weighted : Bool) : Float64
  a, b = expected.bytes, actual.bytes
  error = 0.0
  (a.size // 4).times do |texel|
    4.times do |channel|
      x, y = a[texel * 4 + channel].to_f, b[texel * 4 + channel].to_f
      if weighted && channel < 3
        x *= a[texel * 4 + 3] / 255.0
        y *= b[texel * 4 + 3] / 255.0
      end
      error += (x - y) ** 2
    end
  end
  mse = error / a.size
  mse.zero? ? 99.0 : 10 * Math.log10(255.0 ** 2 / mse)
end

# The building export names shared images by hash. Read the small glTF
# JSON chunks to distinguish albedo from normal and ORM data without
# loading meshes or guessing the role from pixel colors.
private def building_data_maps
  data = Set(String).new
  Dir.glob(File.join(ROOT, "assets/buildings/**/*.glb")) do |path|
    glb = File.open(path) do |io|
      io.seek(12)
      size = io.read_bytes(UInt32, IO::ByteFormat::LittleEndian)
      io.skip(4)
      JSON.parse(io.read_string(size))
    end
    glb["materials"]?.try &.as_a.each do |mat|
      pbr = mat["pbrMetallicRoughness"]?
      {mat["normalTexture"]?, mat["occlusionTexture"]?, pbr.try(&.["metallicRoughnessTexture"]?)}.each do |map|
        next unless map
        source = glb["textures"][map["index"].as_i]["source"].as_i
        uri = glb["images"][source]["uri"]?.try(&.as_s)
        next unless uri
        next if uri.starts_with?("data:")
        data << File.expand_path(URI.decode(uri), File.dirname(path))
      end
    end
  end
  data
end

describe "Tideweave's texture compression" do
  it "compresses every texture except color LUTs: BC7 on desktop, ASTC on Metal" do
    database = Garnet::Content::AssetDatabase.new(ROOT)
    database.register(G::TEXTURE_IMPORTER)
    database.scan
    textures = database.entries("texture").select(&.path.ends_with?(".png"))
    textures.size.should be > 240
    linear_maps = building_data_maps
    linear_maps.size.should be >= 78
    textures.each do |entry|
      settings = entry.settings
      desktop = G::TEXTURE_IMPORTER.complete_settings(Garnet::Content::Importer.resolve_settings(settings, ["desktop", "gl"]))
      metal = G::TEXTURE_IMPORTER.complete_settings(Garnet::Content::Importer.resolve_settings(settings, ["desktop", "metal"]))
      if entry.path.starts_with?("assets/luts/")
        desktop["compression"].should eq(JSON::Any.new("none"))
        metal["compression"].should eq(JSON::Any.new("none"))
        next
      end
      desktop["compression"].should eq(JSON::Any.new("bc7"))
      metal["compression"].as_s.starts_with?("astc_").should be_true
      linear = entry.path.ends_with?("_normal.png") || entry.path.ends_with?("_normal_height_atlas.png") ||
               entry.path.ends_with?("_orm_atlas.png") || linear_maps.includes?(File.expand_path(entry.path, ROOT))
      metal["color_space"].should eq(JSON::Any.new(linear ? "linear" : "srgb"))
      desktop["color_space"].should eq(JSON::Any.new(linear ? "linear" : "srgb"))
    end
  end

  it "imports textures of each kind that look like their sources" do
    cache = File.join(Dir.tempdir, "tideweave-compression-#{Random::Secure.hex(4)}")
    database = Garnet::Content::AssetDatabase.new(ROOT, cache: cache)
    database.register(G::TEXTURE_IMPORTER)
    database.scan
    {"assets/char_koa.png", "assets/portrait_maren.png", "assets/coral_cliff.png", "assets/atlas_baloa.png",
     "assets/atlas_baloa_normal.png", "assets/palm_tree.png"}.each do |path|
      source_bytes = File.size(File.join(ROOT, path))
      source = database.source(path).open { |io| G::STBDecoder.new.decode(io) }
      {["desktop", "gl"], ["desktop", "metal"]}.each do |platforms|
        database.platforms = platforms
        artifact = database.import(path)
        G::KTX2.match?(artifact.open(&.getb_to_end)).should be_true
        texture = G::TEXTURE_IMPORTER.load(artifact, database.effective_settings(path))
        texture.format.compressed?.should be_true
        decoded = artifact.open { |io| G::STBDecoder.new.decode(io) }
        normal = path.ends_with?("_normal.png")
        quality = psnr(source, decoded, !normal)
        # The normal atlases are noisy (normals plus height in alpha); BC7 and
        # ASTC 4x4 hold them at about 30 dB, which renders indistinguishably.
        fail "#{path} on #{platforms.last}: #{quality.round(1)} dB" unless quality >= (normal ? 29 : 32)
        File.size(artifact.as(Garnet::Content::FileSource).path).should be < {source_bytes * 2, 4096}.max
      end
    end
  ensure
    FileUtils.rm_rf(cache) if cache
  end
end
