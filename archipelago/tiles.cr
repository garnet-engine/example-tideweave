require "./scenery"
require "./landscape"

module Garnet::Examples::Tideweave::Archipelago
  struct GroundTile < Garnet::Component
    getter coord : D::CellCoord
    getter field : S::Terrain3D

    def initialize(@coord : D::CellCoord, @field : S::Terrain3D)
    end
  end

  class Landscape
    # The sea chart and distant geometry only need heights. Resolve paint
    # on first use by a ground worker and share it across every local LOD.
    private class Paint
      @splat : Bytes
      @width : Int32
      @height : Int32
      @stride : Int32
      getter atlas : G::Texture
      getter normal : G::Texture

      def initialize(island, asset)
        image = File.open(File.join(ROOT, "assets", asset)) { |io| G::STBDecoder.new.decode(io) }
        # Image#bytes materializes the entire stream. Share one immutable
        # copy across the jobs painting the tiles of this island.
        @splat = image.bytes
        @width, @height, @stride = image.width, image.height, image.row_stride
        path = File.join(ROOT, "assets", "atlas_#{island.id}")
        @atlas = G::Texture.load(Garnet::Content::FileSource.new("#{path}.png"), G::STBDecoder.new, mipmaps: true)
        @normal = G::Texture.load(Garnet::Content::FileSource.new("#{path}_normal.png"),
          G::STBDecoder.new(color_space: G::ColorSpace::Linear), mipmaps: true)
      end

      def weights(u, v)
        i = (v * (@height - 1)).round.to_i * @stride + (u * (@width - 1)).round.to_i * 4
        {@splat[i] / 255_f32, @splat[i + 1] / 255_f32, @splat[i + 2] / 255_f32}
      end
    end

    @art : Paint?
    @paint_lock = Mutex.new

    def terrain_at(x : Int32, z : Int32) : S::Terrain3D?
      art = @paint_lock.synchronize { @art ||= Paint.new(@island, @splat_asset) }
      side = CELL + 1
      heights = Array(Float32).new(side * side)
      pixels = Bytes.new(side * side * 4)
      side.times do |row|
        side.times do |col|
          lx, lz = (x + col).to_f32, (z + row).to_f32
          height, path, port = sample(lx, lz)
          heights << height
          paint(art, pixels, (row * side + col) * 4, lx, lz, height, path, port)
        end
      end
      return if heights.max <= -4.95_f32
      S::Terrain3D.new(width: CELL.to_f32, depth: CELL.to_f32,
        columns: side, rows: side, heights: heights,
        water_y: SEA, cliff_slope: 0.22_f32, tile_scale: 0.24_f32,
        atlas_texture: art.atlas, normal_atlas_texture: art.normal,
        splat_texture: G::Texture.new(G::Image.new(side, side, pixels, color_space: G::ColorSpace::Linear)))
    end

    private def paint(art, pixels, index, x, z, height, path, port) : Nil
      rock = @island.solis? ? smooth((height - 39) / 26_f32) : smooth((height - 14) / 12_f32)
      sand = 1_f32 - smooth((height - 0.8_f32) / 2.5_f32)
      grass = (1_f32 - sand) * (1_f32 - rock)
      earth = 0_f32
      if port > 0
        u = ((x - @origin.x) / @district.width + 0.5_f32).clamp(0_f32, 1_f32)
        v = ((z - @origin.z) / @district.depth + 0.5_f32).clamp(0_f32, 1_f32)
        shore, turf, soil = art.weights(u, v)
        sand = mix(sand, shore, port)
        grass = mix(grass, turf, port)
        earth = soil * port
      end
      width = @island.solis? ? 2.6_f32 : 1.7_f32
      road = smooth((width + 0.8_f32 - path + relief(x, z) * 0.44_f32) / 1.2_f32)
      if @island.solis?
        {LIMONARA, VENTO, CROSSING, SPRING}.each do |center|
          plaza = ::Math.hypot(x - center.x, z - center.z).to_f32
          road = {road, smooth((15 - plaza) / 3_f32)}.max
          if center == VENTO || center == LIMONARA
            # Courtyards and house lots use a pale packed surface. Keep
            # the grass scatter clear of thresholds and shop interiors.
            yard = smooth((42 - plaza + 3 * relief(x, z)) / 9_f32)
            grass = mix(grass, 0.1_f32, yard)
            sand = mix(sand, 0.18_f32, yard)
            earth = mix(earth, 0.72_f32, yard)
          end
        end
      else
        cave = smooth((13 - (x - CAVE.x).abs) / 5_f32) * smooth((17 - (z - CAVE.z).abs) / 5_f32)
        grass *= 1 - cave
        earth = mix(earth, 0.15_f32, cave)
        road *= 1 - 0.78_f32 * cave
      end
      pixels[index] = (mix(sand, 0.06_f32, road) * 255).to_u8
      pixels[index + 1] = (mix(grass, 0.03_f32, road) * 255).to_u8
      pixels[index + 2] = (mix(earth, 0.91_f32, road) * 255).to_u8
      pixels[index + 3] = 255_u8
    end
  end

  # Partition the port's ordinary editable scene rather than maintaining
  # a second copy of every house, NPC, prop and conversation. Bake world
  # coordinates into the node, as behaviors author absolute patrol targets.
  class District
    getter landscape : Landscape
    @models = Landmarks.new
    @nodes = {} of D::CellCoord => Array(JSON::Any)
    EXCLUDED = %w[koa camera trigger_solis_ferry trigger_baloa_ferry]

    def initialize(@island : Island, source : String, @landscape : Landscape)
      JSON.parse(source)["root"]["children"].as_a.each do |node|
        id = node["id"].as_s
        next if EXCLUDED.includes?(id)
        next if %w[terrain water grass sun].any? { |name| id == "#{island.id}_#{name}" }
        components = (node["components"]? || node["overrides"]).as_a
        transform = components.find! { |component| (component["type"]? || component["component"]).as_s == "garnet.transform3d" }["values"]
        fit_waterfront(id, transform) if island.solis?
        x = transform["x"].as_f + island.x
        z = transform["z"].as_f + island.z
        transform.as_h["x"] = JSON::Any.new(x)
        transform.as_h["z"] = JSON::Any.new(z)
        components.each { |component| relocate_targets(component["values"]) }
        coord = D::CellCoord.new((x / CELL).floor.to_i, 0, (z / CELL).floor.to_i)
        (@nodes[coord] ||= [] of JSON::Any) << node
      end
    end

    private def fit_waterfront(id, transform)
      if id.starts_with?("amphora_harbor_")
        x = transform["x"].as_f
        @landscape.frontage.each_cons_pair do |a, b|
          next unless a.x <= x < b.x
          center = a.z + (b.z - a.z) * (x - a.x) / (b.x - a.x)
          transform.as_h["z"] = JSON::Any.new(center - 1.4)
          break
        end
      elsif !id.starts_with?("bollard_")
        return
      end
      transform.as_h["y"] = JSON::Any.new(Landscape::PROMENADE_Y.to_f64)
    end

    private def relocate_targets(values : JSON::Any) : Nil
      values["home"]?.try { |point| relocate(point.as_a) }
      %w[waypoints perches].each do |field|
        values[field]?.try &.as_a.each { |point| relocate(point.as_a) }
      end
    end

    private def relocate(point : Array(JSON::Any)) : Nil
      point[0] = JSON::Any.new(point[0].as_f + @island.x)
      point[2] = JSON::Any.new(point[2].as_f + @island.z)
    end

    def populate(registry : D::Registry, coord : D::CellCoord) : D::Instance
      nodes = @nodes[coord]? || [] of JSON::Any
      root = {"id" => JSON::Any.new("cell_#{coord.x}_#{coord.z}"), "children" => JSON::Any.new(nodes)}
      instance = registry.build(JSON::Any.new({"version" => JSON::Any.new(1_i64), "root" => JSON::Any.new(root)}))
      Scenery.new(@landscape, @models, coord).populate(instance.root)
      instance
    end
  end
end
