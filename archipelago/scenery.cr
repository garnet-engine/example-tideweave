require "./landmarks"
require "./journal"
require "garnet-behaviors"

module Garnet::Examples::Tideweave::Archipelago
  # A cell worker only touches its own detached entities. All layout below
  # uses port-local coordinates. A placement belongs to exactly one cell,
  # even when its footprint or patrol crosses the boundary.
  class Scenery
    alias Collider = Garnet::Physics3D::Scene::Collider
    alias Q = Garnet::Math::Quaternion
    UP      = V.new(0, 1, 0)
    FRONT   = V.new(0, 0, 1)
    QUARTER = (::Math::PI * 0.5).to_f32
    HALF    = ::Math::PI.to_f32

    @island : Island
    @left : Int32
    @top : Int32
    @seed : UInt32
    @rng : Random::PCG32
    @root = Garnet::Entity.new

    def initialize(@land : Landscape, @models : Landmarks, coord : D::CellCoord)
      @island = @land.island
      @left = coord.x * CELL - @island.x
      @top = coord.z * CELL - @island.z
      @seed = (coord.x.to_u32! &* 73856093_u32) ^ (coord.z.to_u32! &* 19349663_u32) ^ 0x1A17C0DE_u32
      @rng = Random.new(@seed)
    end

    def populate(@root : Garnet::Entity) : Nil
      cords
      if @island.solis?
        solis
        limonara
        vento
      else
        baloa
      end
      wilderness
    end

    private def owns?(x, z)
      x >= @left && x < @left + CELL && z >= @top && z < @top + CELL
    end

    private def place(point, yaw = 0, scale = 1)
      entity = Garnet::Entity.new
      entity << S::Transform3D.new(position: @island.world(point), rotation: Q.axis_angle(UP, yaw.to_f32), scale: scale)
      @root << entity
      entity
    end

    private def grounded(x, z)
      V.new(x, @land.height(x.to_f32, z.to_f32), z)
    end

    private def feature(kind, point, yaw = 0, scale = 1)
      return unless owns?(point.x, point.z)
      entity = place(point, yaw, scale)
      entity << Landmark.new(kind)
      entity << @models.fetch(kind)
      entity
    end

    private def prop(id, point, yaw = 0, scale = 1)
      return unless owns?(point.x, point.z)
      entity = place(point, yaw, scale)
      entity << S::Model3D.new("models/#{id}.glb")
      # Dimensions include the node transforms baked into each model.
      cover = case id
              when "prop_ivy"                            then {3.1_f32, 5.8_f32}
              when "prop_hibiscus", "prop_bougainvillea" then {2.8_f32, 4.5_f32}
              when "prop_ferns", "prop_reeds"            then {2.5_f32, 3.7_f32}
              when "prop_sea_oats", "prop_wildflowers"   then {2.5_f32, 3.3_f32}
              when "prop_crag"                           then {2.7_f32, 3.3_f32}
              end
      entity << Canopy.new(cover[0] * scale.to_f32, cover[1] * scale.to_f32) if cover
      entity
    end

    private def solid(point, x, y, z, yaw = 0)
      return unless owns?(point.x, point.z)
      place(point, yaw) << Collider.box(x, y, z, offset: V.new(0, y, 0))
    end

    private def house(plan, point, yaw = 0)
      return unless owns?(point.x, point.z)
      path = "assets/buildings/#{@island.id}_composed_v1/arch_#{plan}/building_blueprint.json"
      place(point, yaw) << Buildings::EnterableBuilding.new(blueprint: path)
    end

    # Use the same trigger, dialogue and patrol systems as the port scenes.
    private def resident(point, sprite, speaker, line, walk = V.new)
      return unless owns?(point.x, point.z)
      person = place(point)
      person << S::Flipbook3D.new(texture_asset: "char_#{sprite}_walk.png", width: 1.72_f32, height: 2.29_f32,
        columns: 8, rows: 4, fps: 8_f32, up_row: 3, down_row: 0, left_row: 1, right_row: 2, playing: false)
      person << S::ContactShadow3D.new
      if walk.length_squared > 0
        person << Garnet::Behaviors::WaypointPatrol.new([@island.world(point), @island.world(point + walk)],
          speed: 1.3_f32, pause_seconds: 3.2_f32)
        person << Garnet::Behaviors::ProximityGreet.new
      end
      dialogue(person, speaker, line)
    end

    private def dialogue(entity, speaker : String, line : String)
      action = DialogueAction.new(speaker, line)
      values = {"speaker" => JSON::Any.new(speaker), "line" => JSON::Any.new(line)}
      link = D::ActionLink(D::TriggerEvent).new("tideweave.dialogue", 1, values, ->(event : D::TriggerEvent) { action.call(event) })
      entity << D::TriggerZone.new(radius: 3.9_f32, actor_tag: "player", on_interact: link)
    end

    private def sign(x, z, line)
      return unless owns?(x, z)
      point = grounded(x, z)
      if post = prop("prop_signpost", point, 0, 1.65)
        dialogue(post, "Waymark", line)
      end
    end

    private def baloa
      sign(-28, -112, "West to Nipa Marsh. East to the banyans and Tide-Glass Grotto.")
      sign(39, -170, "Follow the blue glass north. The shell beach lies southeast.")
      # The bridge crosses the tidal channel between the reed beds. Open the
      # central landing on both sides so a swimmer can climb out.
      deck = BOARDWALK
      if bridge = feature(:boardwalk, deck)
        bridge << S::WalkSurface3D.new(width: WALK_LENGTH, depth: 3.6_f32)
        place(deck) << S::WalkSurface3D.new(width: 8_f32, depth: 7.6_f32)
      end
      # The two banks frame the crossing. Keep a clear channel beside
      # the landing for climbing, swimming and approaching the weaver.
      {-1, 1}.each do |side|
        10.times do |i|
          x = NIPA.x + i * 4.4_f32 - 19.4_f32 + side
          z = NIPA.z + side * (5 + (i % 3) * 1.24_f32)
          if i % 3 != 1 && @land.height(x, z) < SEA - Ocean::Tide::RANGE
            if pad = feature(:lotus, V.new(x, SEA + 0.04, z), i * 0.73, 0.95 + (i % 3) * 0.17)
              pad << FloatOnWater.new(0.55_f32, 0.04_f32, pad[S::Transform3D].rotation)
            end
          end
          bank = grounded(x, z + side * 6)
          next if bank.y > 3.5
          feature(:nipa, bank, i, 1.1 + (i % 4) * 0.19)
          prop("prop_reeds", grounded(x + 1.9, bank.z), i, 0.84)
        end
      end
      resident(deck + V.new(-2, 0, 2.4), "maren", "Sela", "Nipa leaves for the roof, the stems for baskets. Leave the roots for the herons.")
      prop("prop_baskets", deck + V.new(2.7, 0.24, 2.3), 0.42)
      prop("prop_weaving_loom", deck + V.new(1.7, 0.6, -2.8), 0, 1.4)
      # Living arch and a resting place at the fork of the forest trail.
      {-1, 1}.each do |side|
        x = WOOD.x + side * 10
        tree("tree_sacred_banyan", grounded(x, WOOD.z + 5), side * 0.15, 0.93_f32)
        prop("prop_ferns", grounded(x - 1, WOOD.z + 7), 0.56, 0.77)
      end
      prop("prop_campfire", grounded(29, -168))
      prop("prop_bench_coral", grounded(20, -166), QUARTER)
      { {72, -189}, {86, -198}, {96, -205} }.each do |x, row_z|
        feature(:tide_glass, grounded(x, row_z), 0, 0.44)
      end
      cave
      prop("prop_net_rack", grounded(135, -64))
      prop("prop_driftwood", grounded(148, -67), -0.4, 1.5)
      { {134, -71}, {144, -65}, {140, -60}, {149, -61} }.each do |x, row_z|
        prop("prop_shells", grounded(x, row_z), 0.12, 1.3)
      end
    end

    private def cave
      # An open southern mouth, with solid sides and a back wall. The
      # cutaway does not remove either the chamber floor or the colliders.
      if roof = feature(:grotto_roof, CAVE)
        roof << Canopy.new(13_f32, 31_f32)
      end
      {-1, 1}.each do |side|
        pos = CAVE + V.new(8.2 * side, 0, 0)
        feature(:volcanic_wall, pos, -QUARTER * side)
        solid(pos, 1.8, 6, 12)
        feature(:tide_glass, CAVE + V.new(5 * side, 0, 7), side, 0.85)
        feature(:tide_glass, CAVE + V.new(4.6 * side, 0, -6), -side, 1.23)
        prop("prop_ferns", CAVE + V.new(5 * side, 0, 10), 0, 0.77)
      end
      back = CAVE + V.new(0, 0, -11)
      feature(:volcanic_wall, back)
      solid(back, 9, 6, 1.8)
      if altar = feature(:tide_glass, CAVE + V.new(0, 0, -7))
        altar << Collider.cylinder(1.1, 3.4, offset: V.new(0, 1.7, 0))
        altar << S::Light3D.new(G::Light3D.point(V.new(0, 2.8, 1), 13, Garnet::Color.srgb(0.22, 0.92, 1.0), 5.5))
        dialogue(altar, "Tide-glass", "A low note sounds inside the crystal. A second answers from across the sea.")
      end
    end

    private def outcrop(point, angle, scale)
      return unless rock = feature(:outcrop, point, angle, scale)
      rock << Canopy.new(3.7_f32 * scale.to_f32, 8.9_f32 * scale.to_f32)
      rock << Collider.box(2.88, 3.25, 1.41, offset: V.new(0, 2.95, 0))
    end

    private def pass_road
      return unless near_cell?(PASS, 118)
      outcrop(grounded(15, -243), 0.8, 1.1)
      outcrop(grounded(50, -254), -0.6, 1.36)
      outcrop(grounded(-9, -264), -0.43, 1.48)
      # Follow the same grade as the road. Leave a break at the bell
      # arch and each switchback for walkers to get onto the ridge.
      @island.trails.first.each_cons_pair do |start, finish|
        next if start.y < 31 || finish.y < 31
        delta = finish - start
        flat = V.new(delta.x, 0, delta.z)
        along = flat.normalized? || next
        normal = V.new(-along.z, 0, along.x)
        yaw = ::Math.atan2(-along.z, along.x)
        side = start.z < PASS.z || delta.x > 0 ? -1 : 1
        slots = ((flat.length - 10) / 4).to_i
        slots.times do |i|
          point = start + delta * ((7 + i * 4) / flat.length) + normal * (side * 5.4_f32)
          next if within?(point.x, point.z, PASS, 9)
          next unless owns?(point.x, point.z)
          point = grounded(point.x, point.z)
          high = point + along * 2_f32
          low = point - along * 2_f32
          rise = @land.height(high.x, high.z) - @land.height(low.x, low.z)
          roll = ::Math.atan2(rise, 4_f32)
          next unless rail = feature(:parapet, point)
          rail << rail[S::Transform3D].copy_with(rotation: Q.euler(yaw: yaw, roll: roll))
          rail << Collider.box(1.995, 1.34, 0.31, offset: V.new(0, -0.38, 0))
        end
      end
    end

    private def promenade
      @land.frontage.each_cons_pair do |a, b|
        center = (a + b) * 0.5_f32
        next unless owns?(center.x, center.z)
        span = b - a
        width = span.length + 0.19_f32
        next unless block = feature(:promenade, center, ::Math.atan2(-span.z, span.x), V.new(width / 9, 1, 1))
        block << S::WalkSurface3D.new(width: width, depth: 4.4_f32)
      end
    end

    private def solis
      pass_road
      promenade
      if pier = feature(:quay, V.new(-6, 0.96, 16))
        pier << S::WalkSurface3D.new(width: 5.6_f32, depth: 26_f32)
      end
      sign(-9, 5, "Port Solis. Follow the eastern climb to Cantora Pass.")
      sign(42, -97, "Bell Road. Keep to the curves between the two ridges.")
      feature(:bell_arch, PASS, 0.52)
      {-1, 1}.each do |side|
        solid(PASS + V.new(4.18 * side, 0, -2.39 * side), 1.0, 4, 1.1, 0.52)
        prop("prop_amphora", grounded(PASS.x + 5.7 * side, PASS.z + 4), 0, 0.65)
      end
      resident(PASS + V.new(-2.45, 0, 5.2), "bram", "Bell keeper", "Three bells for rain. Two for a laden cart. One for a friend.")
      feature(:aqueduct, CROSSING)
      {-14.4, -4.8, 4.8, 14.4}.each do |x|
        solid(CROSSING + V.new(x, 0, 0), 1, 4, 1.2)
        prop("prop_bougainvillea", CROSSING + V.new(x, 3.65, 1.28), 0, 0.87)
      end
      sign(-3, -348, "West through Vesper Forest to Limonara. East uphill to Alto Vento.")
      sign(-114, -387, "Look for blue jars beneath the olives. The market is just beyond.")
      prop("prop_bench", grounded(-124, -382), 0.34)
      prop("prop_amphora", grounded(-128, -386), 0, 0.83)
      cistern(SPRING + V.new(0, 0, 6))
      {-1, 1}.each do |side|
        tree("tree_cypress", SPRING + V.new(8 * side, 0, 5), 0, 1.05_f32)
        prop("prop_bench", SPRING + V.new(6 * side, 0, 9), side)
        prop("prop_amphora", SPRING + V.new(4 * side, 0, 4))
      end
      resident(SPRING + V.new(3, 0, 1), "maren", "Fonte keeper", "No house owns a spring. Follow either road down to see why.")
    end

    private def cistern(point)
      if well = feature(:cistern, point)
        well << Collider.cylinder(3.39, 1.0, offset: V.new(0, 0.5, 0))
      end
    end

    # An orchard wrapped around an L-shaped row of shops. Leave the
    # southeast lane and the northbound road to Fonte Serena open.
    private def limonara
      c = LIMONARA
      return unless near_cell?(c, 74)
      house("med_townhouse_3s_tower", c + V.new(-21, 0, -18), 0.24)
      house("med_townhouse_plaza", c + V.new(-11, 0, -19))
      house("med_townhouse", c + V.new(10, 0, -20), -0.12)
      house("solis_villa", c + V.new(28, 0, -21), -0.36)
      house("med_townhouse_1s", c + V.new(-23, 0, -2), QUARTER)
      house("med_townhouse_3s", c + V.new(-25, 0, 13), QUARTER)
      house("med_townhouse_plaza", c + V.new(-12, 0, 24), HALF - 0.3)
      house("med_townhouse_1s", c + V.new(4, 0, 24), HALF)
      house("med_townhouse_miller", c + V.new(37, 0, -2), -QUARTER)
      house("med_townhouse", c + V.new(-43, 0, -8), 0.3)
      house("med_townhouse_1s", c + V.new(27, 0, 41), -0.5)
      feature(:mosaic, c + V.new(1, 0, 2))
      cistern(c + V.new(-7, 0, 4))
      { {4, -9, 0_f32}, {13, -9, -0.32_f32}, {-13, -6, QUARTER} }.each do |x, row_z, yaw|
        stall = c + V.new(x, 0, row_z)
        feature(:citrus_stall, stall, yaw)
        solid(stall + Q.axis_angle(UP, yaw).rotate(FRONT), 2.3, 0.63, 0.63, yaw)
      end
      5.times do |row|
        6.times do |col|
          x = col * 6.6 + 1
          z = -48 + row * 5.46
          tree("tree_lemon", c + V.new(x, 0, z), 0.05 * col, 1.12_f32)
        end
      end
      5.times do |row|
        4.times do |col|
          tree("tree_lemon", c + V.new(-48 + col * 5, 0, 3 + row * 6), -0.3, 0.95_f32)
        end
      end
      garden(c, -12, 13)
      garden(c, 20, -7)
      prop("prop_handcart", c + V.new(13, 0, 1), -0.5)
      prop("prop_baskets", c + V.new(5.6, 0, -6), 0.19)
      resident(c + V.new(3, 0, -5), "nerea", "Nela", "Taste the ones with green tips. They came down from the spring this morning.")
      resident(c + V.new(-11, 0, 6), "bram", "Tomas", "The pipes under this square run all the way to Three Arches.", V.new(0, 0, -8))
      resident(c + V.new(8, 0, 7), "maren", "Orchard keeper", "North past the tower, then uphill. Listen for the spring.", V.new(-8, 0, 5))
      resident(c + V.new(22, 0, -29), "bram", "Ivo", "Alto Vento trades flour for our lemons. The mill road circles the mountain.", V.new(-16, 0, 0))
    end

    # Alto Vento straddles the ridge. Its mill yards flank a long north–
    # south cart street, with a flour exchange on the sheltered west side.
    private def vento
      c = VENTO
      return unless near_cell?(c, 74)
      house("med_townhouse_miller", c + V.new(-16, 0, 27), QUARTER)
      house("med_townhouse_1s", c + V.new(-18, 0, 11), QUARTER)
      house("med_townhouse_3s_tower", c + V.new(-17, 0, -5), 1.34)
      house("med_townhouse_3s", c + V.new(-21, 0, -21), 0.5)
      house("med_townhouse_plaza", c + V.new(15, 0, 18), -1.38)
      house("med_townhouse", c + V.new(17, 0, 4), -QUARTER)
      house("med_townhouse_1s", c + V.new(18, 0, -10), -QUARTER)
      house("med_townhouse_miller", c + V.new(38, 0, -20), -0.3)
      house("solis_villa", c + V.new(-39, 0, 5), 0.24)
      house("med_townhouse_3s", c + V.new(36, 0, 9), 0.48)
      mill(c + V.new(16, 0, -32))
      mill(c + V.new(-34, 0, -34))
      mill(c + V.new(31, 0, 32))
      garden(c, -8, -8)
      garden(c, 9, 8)
      feature(:mosaic, c + V.new(-1, 0, 4), QUARTER / 2, 1.07)
      cistern(c + V.new(6, 0, -2))
      {-1, 1}.each do |side|
        5.times do |i|
          tree("tree_cypress", c + V.new(side * 7.2, 0, -23 - i * 7.2), 0.1 * i, 0.82_f32)
        end
        prop("prop_barrels", c + V.new(10 * side, 0, 17), side)
        prop("prop_handcart", c + V.new(11 * side, 0, -19), 0.3 * side)
      end
      resident(c + V.new(-5, 0, 8), "bram", "Miro", "Watch the canvas. When it draws from the west, the ovens in Limonara will be busy.", V.new(0, 0, 10))
      resident(c + V.new(10, 0, 0), "nerea", "Ceramist", "I mark every jar with the blue of our spring.")
      resident(c + V.new(-7, 0, -14), "maren", "Guild keeper", "North between the cypresses to Fonte Serena. South for the port.", V.new(12, 0, 0))
      resident(c + V.new(12, 0, -26), "bram", "Piero", "The singing you hear in the pass is the wind in the bells.")
    end

    private def garden(center, x, z)
      corner = center + V.new(x, 0, z)
      prop("prop_bench", corner)
      prop("prop_amphora", corner + V.new(1.68, 0.3, -0.6), 0, 0.71)
      tree("tree_olive", corner + V.new(-1.52, 0, -2), 0.14, 0.78_f32)
      5.times do |i|
        prop("prop_bougainvillea", corner + V.new(i * 1.16 - 2, 0, -1), i * 0.03, 0.62)
      end
    end

    private def mill(point)
      if tower = feature(:windmill, point)
        tower << Collider.cylinder(3.79, 11, offset: V.new(0, 5.5, 0))
      end
      feature(:canvas_sails, point + V.new(0, 8.72, 4.1))
    end

    private def near_cell?(center, margin)
      center.x >= @left - margin && center.x < @left + CELL + margin &&
        center.z >= @top - margin && center.z < @top + CELL + margin
    end

    private def tree(id, point, yaw, scale)
      return unless entity = prop(id, point, yaw, scale)
      radius, canopy, height = case id
                               when "tree_sacred_banyan" then {1.31_f32, 9.9_f32, 23.2_f32}
                               when "tree_cypress"       then {0.29_f32, 2.8_f32, 16.4_f32}
                               when "tree_olive"         then {0.41_f32, 5.6_f32, 9.2_f32}
                               when "tree_lemon"         then {0.26_f32, 2.3_f32, 4.9_f32}
                               else                           {0.25_f32, 6.6_f32, 13.9_f32}
                               end
      entity << Collider.cylinder(radius, 5, offset: V.new(0, 2.25, 0))
      entity << Canopy.new(canopy * scale, height * scale)
    end

    private def within?(x, z, center, radius)
      (x - center.x) ** 2 + (z - center.z) ** 2 < radius ** 2
    end

    private def wilderness
      # A jittered lattice keeps trunks apart without relying on which
      # neighboring cells finished their jobs first.
      grass = false
      8.times do |row|
        8.times do |col|
          x = @left + col * 8 + 1.65_f32 + @rng.rand.to_f32 * 4.7_f32
          z = @top + row * 8 + 1.65_f32 + @rng.rand.to_f32 * 4.7_f32
          h, road, port = @land.sample(x, z)
          grass ||= h > 1 && h < 48
          next if h < -1.3 || port > 0.78 || road < 4.1
          point = V.new(x, h, z)
          next if reserved?(x, z)
          @island.solis? ? solis_plants(point) : baloa_plants(point)
        end
      end
      if grass
        patch = place(V.new(@left + 32, 0, @top + 32))
        patch << S::FoliageField3D.new(width: 64_f32, depth: 64_f32, count: 1600, seed: @seed,
          min_y: 0.72_f32, max_y: 48_f32, max_slope: 0.34_f32, min_grass_weight: 0.28_f32,
          blade_width: 1.14_f32, blade_height: 0.46_f32, exclude_colliders: false,
          texture_asset: "grass_strip_#{@island.id}.png")
      end
    end

    private def reserved?(x, z)
      if @island.solis?
        within?(x, z, LIMONARA, 58) || within?(x, z, VENTO, 58) ||
          within?(x, z, CROSSING, 17) || within?(x, z, SPRING, 13) || within?(x, z, PASS, 10)
      else
        within?(x, z, CAVE, 19) || within?(x, z, WOOD, 12) ||
          ((x - CAVE.x).abs < 9 && (19..34).includes?(z - CAVE.z))
      end
    end

    private def baloa_plants(point)
      roll = @rng.rand
      angle = (@rng.rand - 0.5) * 1.45
      if within?(point.x, point.z, NIPA, 58) && point.y < 2.2
        marsh_plants(point, roll, angle)
      elsif point.y < SEA
        prop("prop_seaweed_reef", point, angle, 1.3) if roll < 0.3
      elsif point.y > 18
        prop("prop_crag", point - UP * 0.32_f32, angle, 0.91 + roll * 3) if roll < 0.43
      elsif within?(point.x, point.z, WOOD, 74) || within?(point.x, point.z, V.new(-43, 0, -238), 55)
        rainforest(point, roll, angle)
      elsif roll < 0.29
        tree("tree_palm", point, angle * 4, (0.82 + @rng.rand * 0.47).to_f32)
      elsif roll < 0.52
        prop(point.y < 1 ? "prop_sea_oats" : "prop_hibiscus", point, angle, 0.65)
      end
    end

    private def solis_plants(point)
      roll = @rng.rand
      angle = (@rng.rand - 0.5) * 1.35
      if point.y < 1
        prop("prop_sea_oats", point, angle, 0.45) if roll < 0.23
      elsif point.y > 46
        ridge_plants(point, roll, angle)
      elsif within?(point.x, point.z, GROVE, 96) || within?(point.x, point.z, V.new(208, 0, -652), 93)
        olive_grove(point, roll, angle)
      elsif roll < 0.23
        tree(roll < 0.14 ? "tree_olive" : "tree_cypress", point, angle, (0.69 + @rng.rand * 0.5).to_f32)
      elsif roll < 0.42
        prop("prop_wildflowers", point, angle, 0.4)
      end
    end

    private def marsh_plants(point, roll, angle)
      if roll < 0.52
        feature(:nipa, point, angle, 0.85 + @rng.rand * 0.54)
      elsif roll < 0.86
        prop("prop_reeds", point, angle, 0.62 + @rng.rand * 0.44)
      elsif point.y > 0
        tree("tree_palm", point, angle, 0.81_f32)
      end
    end

    private def rainforest(point, roll, angle)
      if roll < 0.43
        tree("tree_sacred_banyan", point, angle, (0.35 + @rng.rand * 0.31).to_f32)
      elsif roll < 0.77
        tree("tree_palm", point, angle, (0.8 + @rng.rand * 0.45).to_f32)
      end
      prop(roll > 0.87 ? "prop_hibiscus" : "prop_ferns", grounded(point.x + 1.2, point.z), angle, 0.54)
    end

    private def ridge_plants(point, roll, angle)
      if roll < 0.34 && @land.road(point.x, point.z)[0] > 10
        outcrop(point, angle, 0.67 + @rng.rand * 0.89)
      elsif roll < 0.58
        prop("prop_wildflowers", point, angle, 0.35)
      end
    end

    private def olive_grove(point, roll, angle)
      if roll < 0.85
        tree(roll > 0.54 ? "tree_cypress" : "tree_olive", point, angle, (0.86 + @rng.rand * 0.49).to_f32)
      end
      prop(roll > 0.7 ? "prop_wildflowers" : "prop_ivy", grounded(point.x - 1.5, point.z), angle, 0.38)
    end
  end
end
