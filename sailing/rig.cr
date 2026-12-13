require "./canvas"
require "./crew"

module Garnet::Examples::Tideweave::Paraw
  struct Rigging < Garnet::Component
  end

  class Rig
    LASHING = 0xffbc4d
    TIMBER  = 0x88462b
    HONEY   = 0xc77b39
    TAR     = 0x42283a
    @wood = G::Material3D.new(physical: G::PhysicalMaterial3D.new(roughness: 0.72_f32), double_sided: true)
    @canvas = Canvas.new
    @crew = Crew.new
    @mast : G::Mesh3D
    @boom : G::Mesh3D
    @tiller : G::Mesh3D
    @line : G::Mesh3D
    @handhold : G::Mesh3D
    @hemp = G::Material3D.new(unlit: true)
    @sheet : G::Mesh3D
    @vane : G::Mesh3D
    @fitted : UInt64?

    def initialize
      @mast = spars
      m = RigMesh.new
      m.spar(V.new(0, -0.06, -0.09), V.new(0, Canvas::RISE, Canvas::WIDTH + 0.12_f32), 0.056, 0.039, HONEY)
      m.spar(V.new(0, Canvas::RISE - 0.067, Canvas::WIDTH - 0.06), V.new(0, Canvas::RISE - 0.025, Canvas::WIDTH + 0.055), 0.052, 0.051, TAR)
      m.oval(Canvas::BLOCK, 0.081, 0.075, 0.092, TAR)
      @boom = m.mesh
      @tiller = cord(0.044, TIMBER)
      @line = cord(0.035, LASHING)
      end_knot = RigMesh.new
      end_knot.oval(V.new, 0.072, 0.09, 0.069, 0xff5c2a)
      end_knot.spar(Y * -0.022_f32, Y * 0.022_f32, 0.078, 0.078, 0xffec95)
      @handhold = end_knot.mesh
      @sheet = cord(0.016, 0xb98748)
      flag = RigMesh.new
      flag.face(V.new(0, 0.03, 0), V.new(0, -0.32, 0), V.new(0, -0.16, 1.29), 0xf53a2e)
      flag.face(V.new(0, -0.26, 0), V.new(0, -0.46, 0), V.new(0, -0.35, 0.87), LASHING)
      @vane = flag.mesh
    end

    private def cord(radius, color)
      m = RigMesh.new
      m.spar(V.new, Y, radius, radius, color, 7)
      m.mesh
    end

    private def spars
      wood = RigMesh.new
      wood.spar(V.new(0, 0.44, -1.29), V.new(0, 6.10, -1.29), 0.087, 0.046, HONEY, 12)
      wood.spar(V.new(0, 5.86, -1.29), V.new(0, 6.16, -1.29), 0.076, 0.071, TAR)
      wood.oval(V.new(0, 6.15, -1.29), 0.096, 0.109, 0.096, LASHING)
      {0.72, 0.83, 1.39, 1.49, 5.72, 5.81}.each do |height|
        wood.spar(V.new(0, height, -1.29), V.new(0, height + 0.061, -1.29), 0.101, 0.101, TIMBER)
      end
      wood.spar(V.new(0, 5.74, -1.29), V.new(0, 1.02, -3.51), 0.016, 0.016, TAR)
      {-1, 1}.each do |side|
        wood.spar(V.new(0, 5.67, -1.29), V.new(side * 1.85, 0.72, -1.98), 0.014, 0.018, TIMBER)
        wood.box(V.new(0, 0.84, 0.91 + side * 0.12), 1.12, 0.108, 0.216, side == 1 ? HONEY : 0xb96a34)
      end
      wood.box(V.new(0, 0.85, 0.042), 0.35, 0.19, 0.26, TIMBER)
      wood.box(V.new(0, 0.963, 0.042), 0.38, 0.06, 0.29, HONEY)
      wood.spar(V.new(0, 0.54, 3.33), V.new(0, 1.17, 3.44), 0.058, 0.059, TAR)
      wood.mesh
    end

    # The original Lapidary asset is a single material primitive. Keep
    # its painted planks, amas and raised ends, but exclude the fixed rig
    # from the index stream. Never mutate the shared model or its cache.
    def fit_hull(boat)
      return if @fitted == boat.id
      draws = boat[S::Drawables3D]? || return
      trimmed = [] of G::Draw3D
      draws.each do |draw|
        mesh = draw.mesh
        vertices = mesh.positions.to_a
        indices = [] of UInt32
        mesh.indices.each_slice(3, reuse: true) do |face|
          next unless face.all? do |idx|
                        y = vertices[3 * idx + 1]
                        z = vertices[3 * idx + 2]
                        y < 0.94_f32 || (z.abs > 3.21_f32 && y < 1.36_f32)
                      end
          indices.concat(face)
        end
        next if indices.empty?
        hull = G::Mesh3D.new(mesh.positions, G::Stream(UInt32).new(indices), mesh.uvs, mesh.normals, mesh.colors,
          extra_uvs: mesh.extra_uvs, tangents: mesh.tangents)
        trimmed << G::Draw3D.new(hull, draw.transform, material: draw.material)
      end
      boat << S::Drawables3D.adopt(trimmed) unless trimmed.empty?
      @fitted = boat.id
    end

    def dress(deck, helm, boat, sea, screen)
      if !helm.aboard? && (anchor = helm.anchor) && deck[S::Drawables3D]?
        return if (anchor.x - sea.focus_x) ** 2 + (anchor.z - sea.focus_z) ** 2 > 85_f32 ** 2
      end
      draws = [] of G::Draw3D
      draws << G::Draw3D.new(@mast, material: @wood)
      draws << @canvas.draw(helm.rig, sea.sim_time)
      draws << G::Draw3D.new(@boom, @canvas.pivot, material: @wood)
      wind = sea.waves.wind_direction
      flutter = 0.10_f32 * ::Math.sin(sea.sim_time * 9_f32).to_f32
      angle = ::Math.atan2(wind.x, wind.z).to_f32 - helm.heading + flutter
      vane = Mat.translation(V.new(0, 6.09, -1.29)).rotate_y(angle).rotate_z(flutter)
      draws << G::Draw3D.new(@vane, vane, material: @wood)
      if actor = boat.children.find(&.has_component?(S::Flipbook3D))
        @crew.update(actor, helm, boat[Ocean::Sailboat].seat_offset, sea.sim_time, screen)
      end
      if helm.righting.inverted?
        lifeline(draws, helm.righting)
      else
        handle = helm.boarded? ? @crew.tiller : V.new(0.26, 1.05, 1.12)
        sheet = helm.boarded? ? @crew.grip : V.new(-0.43, 0.79, 1.81)
        draws << G::Draw3D.new(@tiller, RigMesh.between(V.new(0, 1.12, 3.44), handle), material: @wood)
        draws << G::Draw3D.new(@sheet, RigMesh.between(@canvas.lead, sheet), material: @wood)
      end
      deck << S::Drawables3D.adopt(draws)
    end

    private def lifeline(draws, line)
      pin = V.new(-line.side * 0.59, 0.57, 0.32)
      start = V.new(-line.side * 0.59, -0.14, 0.32)
      draws << G::Draw3D.new(@line, RigMesh.between(pin, start), material: @hemp)
      held = line.stage.rope? && @crew.holding?
      grip = held ? @crew.grip : V.new(0, -0.18, 0.32)
      # The line lifts off the keel and straightens between the far
      # gunwale and both hands as Koa takes up the slack.
      sag = held ? (start.y - grip.y).clamp(0_f32, 0.31_f32) * (1 - line.crossing) : 0_f32
      middle = (start + grip) * 0.5_f32 + Y * sag
      draws << G::Draw3D.new(@line, RigMesh.between(start, middle), material: @hemp)
      draws << G::Draw3D.new(@line, RigMesh.between(middle, grip), material: @hemp)
      draws << G::Draw3D.new(@handhold, Mat.translation(grip), material: @hemp)
    end
  end
end
