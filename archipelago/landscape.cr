require "./chart"
require "garnet-graphics-stb"
require "garnet-scene/world3d"

module Garnet::Examples::Tideweave::Archipelago
  alias G = Garnet::Graphics
  alias S = Garnet::Scene::Components
  alias D = Garnet::SceneData

  # Immutable inputs shared by the terrain, paths, settlement foundations
  # and scatter jobs. Heights at a cell edge are evaluated in island space
  # by both neighbors, independent of visit order or render LOD.
  class Landscape
    getter island : Island
    PROMENADE_Y = 0.78_f32
    getter frontage = [] of V

    private record Span, start : V, dx : Float32, dz : Float32, dy : Float32, inverse : Float32,
      left : Float32, right : Float32, top : Float32, bottom : Float32

    @roads = [] of Span
    @district : S::Terrain3D
    @origin : V
    @splat_asset : String

    def initialize(@island : Island, source : String? = nil)
      path = File.join(ROOT, "scenes", "#{@island.district.split('.').last}.json")
      nodes = JSON.parse(source || File.read(path))["root"]["children"].as_a
      # Use the original, editable line of mooring posts as control
      # points. The port can change shape without a second polyline.
      if island.solis?
        nodes.each do |node|
          next unless node["id"].as_s.starts_with?("bollard_")
          transform = node["components"].as_a.find! { |component| component["type"].as_s == "garnet.transform3d" }["values"]
          @frontage << V.new(transform["x"].as_f, PROMENADE_Y, transform["z"].as_f - 1.34)
        end
        @frontage.sort_by!(&.x)
      end
      terrain = nodes.find! { |node| node["id"].as_s == "#{island.id}_terrain" }
      fields = terrain["components"].as_a.to_h { |component| {component["type"].as_s, component["values"]} }
      position = fields["garnet.transform3d"]
      @origin = V.new(position["x"].as_f, position["y"].as_f, position["z"].as_f)
      data = fields["garnet.terrain3d"]
      @district = S::Terrain3D.new(
        width: data["width"].as_f.to_f32, depth: data["depth"].as_f.to_f32,
        columns: data["columns"].as_i, rows: data["rows"].as_i,
        heights: data["heights"].as_a.map(&.as_f.to_f32))
      @splat_asset = data["splat_asset"].as_s
      @island.trails.each do |trail|
        trail.each_cons_pair do |a, b|
          dx, dz = b.x - a.x, b.z - a.z
          @roads << Span.new(a, dx, dz, b.y - a.y, 1_f32 / (dx * dx + dz * dz),
            {a.x, b.x}.min - 20, {a.x, b.x}.max + 20, {a.z, b.z}.min - 20, {a.z, b.z}.max + 20)
        end
      end
    end

    private def smooth(t : Float) : Float32
      # Older Crystal runtimes widen Float32#abs to Float64. Keep the
      # terrain samples and blending weights on the same precision grid.
      clamped = t.to_f32.clamp(0_f32, 1_f32)
      clamped * clamped * (3_f32 - 2_f32 * clamped)
    end

    private def mix(a : Float32, b : Float32, weight : Float32) : Float32
      a + (b - a) * weight
    end

    private def hill(x, z, cx, cz, rx, rz) : Float32
      u = (x - cx) / rx
      v = (z - cz) / rz
      smooth(1_f32 - u * u - v * v)
    end

    # Positive on land. Different wavelengths break up the elliptical
    # shelf into beaches, coves and promontories at two scales.
    def coast(x : Float32, z : Float32) : Float32
      base = -@island.shelf.distance(x + @island.x, z + @island.z)
      shelf = if @island.solis?
                base + 24 * ::Math.sin(x * 0.025_f32 + z * 0.013_f32) +
                  15 * ::Math.cos(x * 0.047_f32 - z * 0.016_f32)
              else
                base + 10 * ::Math.sin(x * 0.058_f32 + z * 0.028_f32) +
                  7 * ::Math.cos(x * 0.081_f32 - z * 0.054_f32)
              end
      (shelf + 2.4_f32 * ::Math.sin(x * 0.21_f32 + z * 0.14_f32) +
        1.6_f32 * ::Math.cos(x * 0.27_f32 - z * 0.13_f32)).to_f32
    end

    # Keep each original waterfront intact, then feather its outermost
    # samples into the island. Never extend a port's flat seabed offshore.
    def port_weight(x : Float32, z : Float32) : Float32
      dx = (x - @origin.x).abs - @district.width * 0.5_f32
      dz = (z - @origin.z).abs - @district.depth * 0.5_f32
      1_f32 - smooth({dx, dz}.max / 32_f32)
    end

    def road(x : Float32, z : Float32) : Tuple(Float32, Float32)
      closest = 400_f32
      grade = 0_f32
      @roads.each do |span|
        next if x < span.left || x > span.right || z < span.top || z > span.bottom
        rx, rz = x - span.start.x, z - span.start.z
        t = ((rx * span.dx + rz * span.dz) * span.inverse).clamp(0_f32, 1_f32)
        rx -= span.dx * t
        rz -= span.dz * t
        square = rx * rx + rz * rz
        next if square >= closest
        closest = square
        grade = span.start.y + span.dy * t
      end
      {::Math.sqrt(closest).to_f32, grade}
    end

    def height(x : Float32, z : Float32) : Float32
      sample(x, z)[0]
    end

    def sample(x : Float32, z : Float32) : Tuple(Float32, Float32, Float32)
      port = port_weight(x, z)
      shore = coast(x, z)
      return {-5_f32, 20_f32, 0_f32} if shore < -42 && port == 0
      height = @island.solis? ? solis(x, z) : baloa(x, z)
      beach = (SEA + 0.115_f32 * shore).clamp(-5_f32, 4_f32)
      height = mix(beach, height, smooth((shore - 7) / 48_f32))
      if port > 0
        height = mix(height, @district.sample_local_height(x - @origin.x, z - @origin.z), port)
      end
      distance, grade = road(x, z)
      # Ease into the existing climb behind the village without moving
      # foundations, carving a level trail through the high ground beyond.
      weight = 1_f32 - smooth((distance - 3.4_f32) / 14_f32)
      height = mix(height, grade, weight * smooth((-z - 73) / 18_f32))
      if @island.solis?
        # The arch foundations, bell keeper and approach share a level sill.
        height = mix(height, PASS.y, smooth((16 - ::Math.hypot(x - PASS.x, z - PASS.z).to_f32) / 8_f32))
      else
        # The path crosses a real inlet. Carve it *after* grading the
        # roads so the footbridge, not a hidden sandbar, carries walkers.
        dx = (x - NIPA.x).abs
        dz = (z - NIPA.z + 2 * ::Math.sin(x * 0.097_f32)).abs
        creek = smooth((WALK_LENGTH * 0.5_f32 - dx) / 8_f32) * smooth((17 - dz) / 10_f32)
        height = mix(height, -1.95_f32 + relief(x, z) * 0.4_f32, creek)
      end
      {height, distance, port}
    end

    private def relief(x, z) : Float32
      (0.6_f32 * ::Math.sin(x * 0.062_f32 + z * 0.045_f32) +
        0.28_f32 * ::Math.cos(z * 0.094_f32 - x * 0.073_f32) +
        0.12_f32 * ::Math.sin(z * 0.23_f32 + x * 0.16_f32)).to_f32
    end

    private def baloa(x, z) : Float32
      level = 8_f32 + 2.3_f32 * relief(x, z) + 11 * hill(x, z, 0, -128, 102, 115)
      level += 32 * hill(x, z, 110, -246, 81, 79) + 19 * hill(x, z, -36, -266, 100, 74)
      level += 11 * hill(x, z, -144, -64, 65, 60)
      # A tidal inlet meanders in from the west through the nipa beds.
      channel = (z + 168 + 8_f32 * ::Math.sin(x * 0.11_f32)).abs
      wet = {hill(x, z, -122, -159, 72, 63), smooth((24 - channel) / 15_f32) * smooth((-x - 115) / 40_f32)}.max
      mud = -0.4_f32 + 2.1_f32 * relief(x, z) - 1.75_f32 * smooth((9 - channel) / 6_f32)
      level = mix(level, mud, wet)
      # Cut a dry chamber into the cliff. A separate arched mesh crowns it.
      cave = smooth((18 - (x - CAVE.x).abs) / 10_f32) * smooth((25 - (z + 228).abs) / 11_f32)
      mix(level, CAVE.y, cave)
    end

    private def solis(x, z) : Float32
      level = 14_f32 + 5 * relief(x, z) + 14 * hill(x, z, 8, -410, 465, 351)
      level += 95 * hill(x, z, -130, -240, 198, 117) + 103 * hill(x, z, 156, -255, 194, 146)
      level += 49 * hill(x, z, 9, -223, 165, 130) + 46 * hill(x, z, -355, -263, 112, 138)
      level += 47 * hill(x, z, -62, -697, 245, 155) + 34 * hill(x, z, 274, -563, 169, 155)
      level += 27 * hill(x, z, -260, -601, 129, 97)
      # A saddle between the two peaks. The trail traverses a broad
      # shoulder instead of boring a slot through the middle of a summit.
      saddle = 7_f32 + 43 * smooth((-z - 74) / 168_f32) - 23 * smooth((-z - 247) / 99_f32)
      saddle += 2.4_f32 * relief(x, z) + (x.abs.to_f32 - 37).clamp(0_f32, 100_f32) * 0.18_f32
      blend = smooth((128 - x.abs) / 73_f32) * smooth((-z - 80) / 37_f32) * smooth((z + 358) / 40_f32)
      level = mix(level, saddle, blend)
      {LIMONARA, VENTO, SPRING, CROSSING}.each do |center|
        pad = center == SPRING || center == CROSSING ? 22_f32 : 64_f32
        distance = ::Math.hypot(x - center.x, z - center.z).to_f32
        level = mix(level, center.y, smooth((pad + 27 - distance) / 27_f32))
      end
      level
    end
  end
end
