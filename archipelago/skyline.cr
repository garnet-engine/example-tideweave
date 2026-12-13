require "./tiles"

module Garnet::Examples::Tideweave::Archipelago
  struct Headland < Garnet::Component
    getter coord : D::CellCoord

    def initialize(@coord : D::CellCoord)
    end
  end

  # Draw-only headlands use the same border vertices as a ground tile,
  # with a sparse interior and vertex colors. They never instantiate a
  # settlement, load a model, or register a height probe or physics body.
  class Skyline
    RADIUS  = 20
    PATTERN = S::Terrain3D.new(width: CELL.to_f32, depth: CELL.to_f32,
      columns: CELL + 1, rows: CELL + 1, mesh_step: 16).build_mesh
    FLAT     = PATTERN.positions.to_a
    MATERIAL = G::Material3D.new(casts_shadow: false, double_sided: false)
    @source : String?
    getter cells : D::CellStreamer
    getter first : D::CellCoord
    getter last : D::CellCoord
    @land : Landscape?
    @lock = Mutex.new

    def initialize(@island : Island, @registry : D::Registry, root : Garnet::Entity)
      @cells = D::CellStreamer.new(@registry, parent: root, cell_size: CELL.to_f32,
        load_radius: RADIUS, max_entities_per_frame: 24)
      @first = D::CellCoord.new((@island.x + @island.min_x) // CELL, 0, (@island.z + @island.min_z) // CELL)
      @last = D::CellCoord.new((@island.x + @island.max_x - 1) // CELL, 0, (@island.z + @island.max_z - 1) // CELL)
      @cells.register_grid(@first, @last) { |coord| build(coord) }
    end

    def source : String
      @lock.synchronize { port_source }
    end

    def landscape : Landscape
      @lock.synchronize { @land ||= Landscape.new(@island, port_source) }
    end

    private def port_source : String
      @source ||= @registry.scene_asset_source?(@island.district) || raise "No port source for #{@island.district}"
    end

    private def build(coord)
      wx = coord.x * CELL + CELL // 2
      wz = coord.z * CELL + CELL // 2
      entity = Garnet::Entity.new
      if mesh = sample(landscape, wx - @island.x, wz - @island.z)
        entity << Headland.new(coord)
        entity << S::Transform3D.new(position: V.new(wx, 0, wz))
        entity << S::Drawables3D.new([G::Draw3D.new(mesh, material: MATERIAL)])
      end
      D::Instance.new(entity, {} of String => Garnet::Entity)
    end

    private def sample(land, ox, oz)
      points = FLAT.dup
      highest = -5_f32
      PATTERN.vertex_count.times do |i|
        j = i * 3
        h = land.height(ox + points[j], oz + points[j + 2])
        points[j + 1] = h
        highest = h if h > highest
      end
      return if highest < SEA - 1
      normals = Array(Float32).new(points.size)
      colors = Array(Float32).new(PATTERN.vertex_count * 4)
      PATTERN.vertex_count.times do |i|
        j = i * 3
        x, y, z = ox + points[j], points[j + 1], oz + points[j + 2]
        n = V.new(y - land.height(x + 2, z), 2, y - land.height(x, z + 2)).normalized
        normals << n.x << n.y << n.z
        beach = ((3 - y) / 3).clamp(0_f32, 1_f32)
        rock = {((y - 40) / 35).clamp(0_f32, 1_f32), 1_f32 - n.y}.max
        colors << (0.098_f32 + 0.48_f32 * beach + 0.28_f32 * rock)
        colors << (0.246_f32 + 0.21_f32 * beach + 0.071_f32 * rock)
        colors << (0.115_f32 + 0.13_f32 * beach + 0.17_f32 * rock) << 1_f32
      end
      G::Mesh3D.new(G::Stream(Float32).new(points), PATTERN.indices,
        normals: G::Stream(Float32).new(normals), colors: G::Stream(Float32).new(colors))
    end
  end
end
