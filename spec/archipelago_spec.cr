require "spec"
require "file_utils"
require "random/secure"
require "garnet-storage"
require "garnet-graphics-stb"
require "garnet-model-gltf"
require "garnet-behaviors"
require "garnet-engine/default_plugins"
require "../handlers"

private alias AW = Garnet::Examples::Tideweave::Archipelago
private alias AV = Garnet::Math::Vec3
private alias AC = Garnet::Scene::Components
private alias AT = Garnet::Examples::Tideweave

private def dry_area(surface : AW::Landscape) : Int32
  area = 0
  island = surface.island
  island.min_z.step(to: island.max_z, by: 4) do |row_z|
    island.min_x.step(to: island.max_x, by: 4) do |x|
      h = surface.height(x.to_f32, row_z.to_f32)
      if x == island.min_x || x == island.max_x || row_z == island.min_z || row_z == island.max_z
        h.should be < AW::SEA - 2
      end
      area += 16 if h > AW::SEA
    end
  end
  area
end

private def trail_height(surface, point)
  if surface.island == AW::BALOA && (point.x - AW::BOARDWALK.x).abs <= AW::WALK_LENGTH / 2 &&
     (point.z - AW::BOARDWALK.z).abs < 1.8
    return AW::BOARDWALK.y
  end
  surface.height(point.x, point.z)
end

describe "Tideweave archipelago geography" do
  it "makes two closed island coasts, preserving the ports and growing Baloa to about five times its dry area" do
    baloa = AW::Landscape.new(AW::BALOA)
    solis = AW::Landscape.new(AW::SOLIS)
    area = dry_area(baloa)
    area.should be_close(5 * 24_670, 12_000)
    dry_area(solis).should be > area * 4
    baloa.height(-2_f32, 8.5_f32).should be_close(0.325_f32, 0.2_f32)
    solis.height(8.5_f32, -36_f32).should be_close(6.762_f32, 0.2_f32)
    baloa.height(-80_f32, 14_f32).should be < AW::SEA - 0.8_f32
    solis.height(-130_f32, -240_f32).should be > 75_f32
  end

  it "limits shallow water samples to overlapping cells, including a seam" do
    world = Garnet::World.new
    terrain = Garnet::Scene::TerrainSampler.new
    {0, 64, 512}.each do |x|
      world.spawn(AC::Transform3D.new(position: AV.new(x, 0, 0)),
        AC::Terrain3D.new(width: 64_f32, depth: 64_f32, height_offset: x.to_f32))
    end
    window = AT::Ocean::Plugin.seabed_window(world, terrain, 30_f32, 0_f32, 16_f32)
    window.patches.size.should eq(2)
    window.sample_height(30_f32, 2_f32).should eq(0_f32)
    window.sample_height(34_f32, 2_f32).should eq(64_f32)
  ensure
    world.try &.close
  end

  it "shares the two terrain atlas handles across an island, keeping normals linear and cell paint independent" do
    landscape = AW::Landscape.new(AW::SOLIS)
    a = landscape.terrain_at(0, -192) || fail "missing western tile"
    b = landscape.terrain_at(64, -192) || fail "missing eastern tile"
    atlas = a.atlas_texture || fail "missing albedo"
    normals = a.normal_atlas_texture || fail "missing normals"
    paint = a.splat_texture || fail "missing western paint"
    atlas.resource.should be(b.atlas_texture.try(&.resource))
    normals.resource.should be(b.normal_atlas_texture.try(&.resource))
    normals.resource.info.color_space.linear?.should be_true
    other = b.splat_texture || fail "missing eastern paint"
    paint.resource.should_not be(other.resource)
    65.times { |i| a.heights[i * 65 + 64].should eq(b.heights[i * 65]) }
  end

  it "keeps sub-metre wave vertices under the hull even when the ocean spans the entire crossing" do
    high = AT::Ocean::LodMeshBuilder.build(3000_f32, 3000_f32, 84)
    low = AT::Ocean::LodMeshBuilder.build(3000_f32, 3000_f32, 48)
    low.indices.size.should be < high.indices.size
    high.indices.size.should be < 140_000
    row = high.positions.to_a.each_slice(3).select { |xyz| xyz[2].abs < 0.001 }.map(&.[0]).to_a
    row.first.should eq(-1500)
    row.last.should eq(1500)
    row.each_cons_pair do |a, b|
      (b - a).should be > 0
      (b - a).should be < 0.55 if a.abs <= 4
    end
  end

  it "keeps the marked sea lane below the paraw keel, including both landings" do
    surfaces = AW::ISLANDS.map { |island| AW::Landscape.new(island) }
    AW::SEA_LANE.each_cons_pair do |from, finish|
      steps = (finish - from).length.ceil.to_i
      (0..steps).each do |i|
        point = from + (finish - from) * (i.to_f32 / steps)
        surfaces.each do |surface|
          surface.height(point.x - surface.island.x, point.z - surface.island.z).should be < AW::SEA - 0.95_f32
        end
      end
    end
  end

  it "carries the marsh crossing over a real swim channel and leaves the banks dry" do
    surface = AW::Landscape.new(AW::BALOA)
    {-28, 28}.each { |offset_x| surface.height(AW::NIPA.x + offset_x, AW::NIPA.z).should be > AW::SEA }
    {-16, 0, 16}.each do |offset_x|
      {-5, 0, 5}.each do |offset_z|
        surface.height(AW::NIPA.x + offset_x, AW::NIPA.z + offset_z).should be < AW::SEA - 0.9
      end
    end
  end

  it "crosses a mountain saddle with space for the bells and a view behind the traveller" do
    surface = AW::Landscape.new(AW::SOLIS)
    (0..40).each do |depth|
      y = surface.height(AW::PASS.x, AW::PASS.z + depth)
      y.should be < AW::PASS.y + 2 + 0.38 * depth
    end
    {-7, 7}.each do |offset_x|
      surface.height(AW::PASS.x + offset_x, AW::PASS.z).should be_close(AW::PASS.y, 0.3)
    end
    surface.height(156_f32, -255_f32).should be > AW::PASS.y + 38
    surface.height(-130_f32, -240_f32).should be > AW::PASS.y + 38
  end

  it "keeps the trails walkable through the forest, over the pass and into both inland towns" do
    AW::ISLANDS.each do |island|
      surface = AW::Landscape.new(island)
      island.trails.each do |trail|
        trail.each_cons_pair do |from, finish|
          steps = (finish - from).length.ceil.to_i
          last = trail_height(surface, from)
          (1..steps).each do |i|
            point = from + (finish - from) * (i.to_f32 / steps)
            height = trail_height(surface, point)
            raise "underwater path at #{point}" if height <= AW::SEA
            raise "broken grade at #{point}: #{last} to #{height}" if (last - height).abs > 0.65_f32
            last = height
          end
        end
      end
    end
  end
end

private def voyage_world(storage : Garnet::Storage? = nil) : Garnet::World
  world = Garnet::World.new
  world.add_resource(AT::GameFiles.catalog)
  world.add_plugins(Garnet::DefaultPlugins.headless(project_dir: File.expand_path("..", __DIR__)) do |registry|
    registry.register_all(AT)
  end)
  world.add_plugins(Garnet::Behaviors::Plugins.new)
  world.add_plugin(AT::Plugin.new)
  world.add_plugin(AW::Persistence.new(storage)) if storage
  world.resource(AT::Ocean::Simulation).apply_preset(AT::Ocean::QualityPreset::Low)
  world.frame(1_f32 / 60)
  world
end

private def wait_for_map(world : Garnet::World) : Nil
  deadline = Time.instant + 30.seconds
  # Physics seats Koa in post_update, then streaming follows on the next frame.
  2.times { world.frame(1_f32 / 60) }
  loop do
    world.frame(1_f32 / 60)
    break if world.resource(AW::State).settled? && world.jobs.idle?
    raise "map failed to settle" if Time.instant > deadline
    sleep 3.milliseconds
  end
  3.times { world.frame(1_f32 / 60) }
end

private def node_in_world(world : Garnet::World, id : String) : Garnet::Entity?
  world.query(Garnet::SceneData::SceneNode) { |entity, node| return entity if node.id == id }
  nil
end

private def tap_helm(world, key)
  devices = world.resource(Garnet::Input::Devices)
  devices.key(key, Garnet::Input::Transition::Press)
  world.frame(1_f32 / 60)
  devices.key(key, Garnet::Input::Transition::Release)
  world.frame(1_f32 / 60)
end

private def sail_to(world, destination)
  state = world.resource(AT::Ocean::SailingState)
  boat = state.boat || fail("no hull")
  plugin = world.plugin(Garnet::Physics3D::Scene::Plugin)
  physics = plugin.physics(boat)
  hull = plugin.body?(boat) || fail("no hull body")
  berth = destination.world(destination.berth)
  previous = physics.pose(hull).position
  tap_helm(world, Garnet::Input::Key::F)
  state.course.should_not be_nil
  offshore = false
  life = world.resource(AW::SeaLife)
  alongside = Set(Symbol).new
  # Six actual fixed Rapier steps per rendered frame. Passing this test
  # requires wind, thrust and rudder input in both directions.
  4800.times do |frame|
    world.frame(0.1_f32)
    pose = physics.pose(hull)
    point = pose.position
    (point - previous).length.should be < 2.6_f32
    pose.orientation.rotate(AV.new(0, 1, 0)).y.should be > 0.56_f32
    offset = (AW::SEA_LANE.size - 1).times.min_of do |leg|
      a, b = AW::SEA_LANE[leg], AW::SEA_LANE[leg + 1]
      span = b - a
      t = ((point - a).dot(span) / span.length_squared).clamp(0_f32, 1_f32)
      AW::Course.range(point, a + span * t)
    end
    offset.should be < 12_f32
    previous = point
    offshore ||= world.resource(AW::State).regions.empty?
    if visitor = life.members.first?
      alongside << visitor.kind if AW::Course.range(visitor.position, point) < 9_f32
    end
    if ENV["TIDEWEAVE_TRACE"]? && frame % 250 == 0
      STDERR.puts "#{frame // 10}s for #{destination.id} at #{point}, #{state.speed.round(2)} m/s"
    end
    break if state.course.nil?
  end
  offshore.should be_true
  alongside.should eq(Set{:shoal, :shark})
  state.course.should be_nil
  (previous - berth).length.should be < 8_f32
  wait_for_map(world)
  state.boarded?.should be_true
  tap_helm(world, Garnet::Input::Key::G)
  state.boarded?.should be_false
  world.resource(AT::Ocean::SwimState).in_water_mode?.should be_false
  koa = world.first?(AC::CharacterController3D).try(&.first) || fail "missing AC::CharacterController3D"
  dock = destination.world(destination.dock)
  (koa[AC::Transform3D].position - dock).length.should be < 0.45_f32
  ground = world.resource(Garnet::Scene::CollisionWorld3D)
  ground.sample_ground_y(world, dock.x, dock.z).should be_close(dock.y, 0.06)
end

# Take normal capsule-sized steps through the resident colliders. Render
# only at intervals, allowing the next cells to load as a walker approaches.
private def walk_route(world, island, waypoints)
  koa = world.first?(AC::CharacterController3D).try(&.first) || fail "missing AC::CharacterController3D"
  controller = koa[AC::CharacterController3D]
  ground = world.resource(Garnet::Scene::CollisionWorld3D)
  point = koa[AC::Transform3D].position
  reference = point
  waypoints.each do |waypoint|
    target = island.world(waypoint)
    from = point
    steps = (AW::Course.range(from, target) / 0.28).ceil.to_i
    steps.times do |i|
      expected = from + (target - from) * ((i + 1).to_f32 / steps)
      delta = expected - point
      point = ground.move(world, point, delta, controller.radius, controller.height, ignore: koa)
      if AW::Course.range(point, expected) > 0.55 || point.y < AW::SEA
        raise "route blocked in #{island.id} at #{island.local(point)}, expected #{island.local(expected)} on way to #{waypoint}"
      end
      next if AW::Course.range(point, reference) < 20 && i < steps - 1
      koa << AC::Transform3D.new(position: point)
      wait_for_map(world)
      world.resource(AT::Ocean::SwimState).in_water_mode?.should be_false
      point = reference = koa[AC::Transform3D].position
    end
  end
end

describe "Tideweave continuous world" do
  {% if flag?(:execution_context) %}
    around_each do |example|
      err : Exception? = nil
      Fiber::ExecutionContext::Isolated.new("archipelago-spec") do
        example.run
      rescue ex
        err = ex
      end.wait
      if failure = err
        raise failure
      end
    end
  {% end %}

  it "keeps the player, camera and hull alive across an empty sea, unloads each city and streams it back" do
    world = voyage_world
    manager = world.resource(Garnet::SceneData::SceneManager)
    manager.active_id.should eq(AW::ID)
    manager.database.should be_nil
    manager.artifacts.should be_empty
    wait_for_map(world)
    state = world.resource(AW::State)
    active = manager.active || fail("no overworld")
    koa = active.instance["koa"]
    camera = active.instance["camera"]
    boat = world.resource(AT::Ocean::SailingState).boat || fail("missing paraw")
    dock = node_in_world(world, "dock_west_harbor") || fail("missing dock")
    node_in_world(world, "villa_mid_w").should be_nil
    node_in_world(world, "trigger_solis_ferry").should be_nil
    world.resource(AT::Ocean::SwimState).in_water_mode?.should be_false
    terrain = world.resource(Garnet::Scene::TerrainSampler)
    levels = Set(Int32).new
    world.query(AC::Terrain3D) { |_, tile| levels << tile.mesh_step }
    levels.should contain(1)
    levels.max.should be > 1
    terrain.sample_height(world, 0_f32, 0_f32).should_not be_nil
    terrain.sample_height(world, AW::SOLIS.x.to_f32, 0_f32).should be_nil
    AT::Ocean::BuoyancyAndSailingPlugin.board_boat(world).should be_true
    physics = world.plugin(Garnet::Physics3D::Scene::Plugin).physics(boat)
    body = world.plugin(Garnet::Physics3D::Scene::Plugin).body?(boat) || fail("missing hull")
    physics.teleport(body, AW::SEA_LANE[3])
    wait_for_map(world)
    dock.dead?.should be_true
    world.count(AT::Buildings::EnterableBuilding).should eq(0)
    world.count(AC::Terrain3D).should eq(0)
    state.height(0_f32, 0_f32).should be_nil
    cache = world.resource(AT::Buildings::BlueprintCache)
    cache.tiles.size.should eq(0)
    cache.textures.size.should eq(0)
    cache.blueprints.size.should eq(0)
    cache.docks.size.should eq(0)
    # Both islands still have a recognizable silhouette, with no distant
    # colliders, active towns, or additional water cameras.
    headlands = [] of Garnet::Entity
    world.query(AC::Drawables3D, AC::Transform3D) do |entity, _, transform|
      pos = transform.position
      headlands << entity if pos.z < -95 && (pos.x - AW::SOLIS.x).abs < 300 && !entity.has_component?(AC::Terrain3D)
    end
    headlands.size.should be > 8
    peak = headlands.find! { |child| (child[AC::Transform3D].position.x - AW::SOLIS.x).abs < 64 }
    peak.has_component?(Garnet::Physics3D::Scene::Collider).should be_false
    physics.teleport(body, AW::SEA_LANE.last)
    wait_for_map(world)
    villa = node_in_world(world, "villa_mid_w") || fail("missing Solis district")
    villa[AC::Transform3D].position.x.should be_close(AW::SOLIS.x - 23, 0.01)
    terrain.sample_height(world, AW::SOLIS.x.to_f32, -36_f32).should_not be_nil
    state.island.should eq(AW::SOLIS)
    world.resource(AT::Ocean::Simulation).waves.shore_center_x.should be_close(AW::SOLIS.x, 2)
    world.count(AC::CharacterController3D).should eq(1)
    world.count(AC::ScreenCamera3D).should eq(1)
    world.count(AC::WaterPlane3D).should eq(1)
    world.count(AT::Ocean::Sailboat).should eq(1)
    manager.active.should be(active)
    manager.instance.try(&.["camera"]).should be(camera)
    manager.instance.try(&.["koa"]).should be(koa)
    world.resource(AT::Ocean::SailingState).boat.should be(boat)
    physics.teleport(body, AW::SEA_LANE.first)
    wait_for_map(world)
    villa.dead?.should be_true
    peak.dead?.should be_true
    node_in_world(world, "dock_west_harbor").should_not be_nil
    state.island.should eq(AW::BALOA)
  ensure
    world.try &.close
  end

  it "switches terrain and water quality without replacing the active district, boat or ground probe" do
    world = voyage_world
    wait_for_map(world)
    map = world.resource(AW::State)
    root = map.root || fail "missing map root"
    root.has_component?(AC::GroupedDraws3D).should be_true
    streamer = map.regions["baloa"].ground
    streamer.load_radius.should eq(3)
    start = streamer.loaded_cells.size
    images = world.resource(AT::Buildings::BlueprintCache).textures
    images.size.should be > 1
    images.each_value do |texture|
      info = texture.resource.info
      {info.width, info.height}.max.should be <= 1024
    end
    boat = world.resource(AT::Ocean::SailingState).boat
    plaza = map.height(-2_f32, 8.5_f32)
    root[AC::CascadedShadow3D].resolution.should be <= 1024
    root[AC::SSAO3D]?.should be_nil
    root[AC::LODSettings3D]?.should eq(AC::LODSettings3D.low)
    root[AC::PlanarReflection3D]?.should be_nil
    2.times { tap_helm(world, Garnet::Input::Key::Q) }
    wait_for_map(world)
    streamer.load_radius.should eq(root[AW::Overworld].horizon)
    streamer.loaded_cells.size.should be > start
    root[AC::CascadedShadow3D].resolution.should eq(2048)
    root[AC::SSAO3D]?.should_not be_nil
    root[AC::LODSettings3D]?.should eq(AC::LODSettings3D.high)
    root[AC::PlanarReflection3D]?.should_not be_nil
    map.height(-2_f32, 8.5_f32).should eq(plaza)
    map.regions["baloa"].ground.should be(streamer)
    world.resource(AT::Ocean::SailingState).boat.should be(boat)
  ensure
    world.try &.close
  end

  it "walks from the beach to the paraw, crosses the marsh boardwalk and enters the grotto" do
    world = voyage_world
    wait_for_map(world)
    port = AW::BALOA
    walk_route(world, port, [AV.new(-6, 0, 8), port.dock])
    walk_route(world, port, [AV.new(-6, 0, 8), AV.new(6, 0, -7), AV.new(11, 0, -12),
                             AV.new(0, 0, -29), AV.new(-11, 0, -34), AV.new(-1, 0, -49),
                             AV.new(-11, 0, -57), AV.new(-13, 0, -74)] + port.trails[0])
    walk_route(world, port, port.trails[1])
    walk_route(world, port, port.trails[2].last(3))
    walk_route(world, port, port.trails[2].last(4).reverse + port.trails[3])
    port.sites.each { |site| world.resource(AW::Journal).discovered.should contain(site.id) }
  ensure
    world.try &.close
  end

  it "walks from the Solis pier through the mountain pass to both towns and around the spring loop" do
    world = voyage_world
    port = AW::SOLIS
    koa = world.first?(AC::CharacterController3D).try(&.first) || fail "missing AC::CharacterController3D"
    koa << AC::Transform3D.new(position: port.world(port.dock))
    wait_for_map(world)
    # Travel the stone waterfront in both directions before going inland.
    harbor = AW::Landscape.new(port).frontage
    turn = AV.new(-6, 0.96, 13)
    walk_route(world, port, [turn] + harbor.first(9).reverse + harbor + harbor.last(4).reverse + [turn])
    walk_route(world, port, [AV.new(-6, 0, -3), AV.new(6, 0, -34),
                             AV.new(11, 0, -36), AV.new(27, 0, -39), AV.new(38, 0, -49)] + port.trails[0])
    walk_route(world, port, port.trails[1] + port.trails[3] + port.trails[2].reverse)
    port.sites.each { |site| world.resource(AW::Journal).discovered.should contain(site.id) }
  ensure
    world.try &.close
  end

  it "sails from Baloa to Solis and back on the wind, disembarking on the two actual piers" do
    world = voyage_world
    wait_for_map(world)
    sailing = world.resource(AT::Ocean::SailingState)
    original = sailing.boat
    tap_helm(world, Garnet::Input::Key::G)
    sailing.boarded?.should be_false
    koa = world.first?(AC::CharacterController3D).try(&.first) || fail "missing AC::CharacterController3D"
    koa << AC::Transform3D.new(position: AW::BALOA.dock)
    world.frame(0.016_f32)
    tap_helm(world, Garnet::Input::Key::E)
    sailing.boarded?.should be_true
    tap_helm(world, Garnet::Input::Key::F)
    sailing.course.should_not be_nil
    tap_helm(world, Garnet::Input::Key::A)
    sailing.course.should be_nil
    sail_to(world, AW::SOLIS)
    tap_helm(world, Garnet::Input::Key::G)
    sailing.boarded?.should be_true
    sail_to(world, AW::BALOA)
    sailing.boat.should be(original)
    world.resource(Garnet::SceneData::SceneManager).active_id.should eq(AW::ID)
  ensure
    world.try &.close
  end
  it "resumes on deck in open water, takes a knot ashore and remembers it on the next visit" do
    dir = Path[Dir.tempdir] / "tideweave-#{Random::Secure.hex(8)}"
    storage = Garnet::Storage.new("tideweave-test", root: dir)
    slots = storage.saves(AW::Voyage, version: 1)
    initial = AW::Voyage.new
    initial.player = initial.hull = {743_f32, AW::SEA, 127_f32}
    initial.mode = "sailing"
    initial.destination = "baloa"
    initial.yaw = 1.6_f32
    initial.discovered = ["baloa", "solis"]
    initial.quality = "Low"
    initial.tide_time = AT::Ocean::Tide::PERIOD / 4
    slots.save("voyage", initial)
    world = voyage_world(storage)
    wait_for_map(world)
    state = world.resource(AT::Ocean::SailingState)
    state.boarded?.should be_true
    state.destination.should eq(AW::BALOA)
    state.heading.should be_close(1.6, 0.03)
    sea = world.resource(AT::Ocean::Simulation)
    sea.waves.base_y.should be_close(AW::SEA + AT::Ocean::Tide::RANGE, 0.01)
    sea.waves.exposure(743_f32, 127_f32).should eq(1_f32)
    camera = world.first?(AC::CameraFollow3D).try(&.first) || fail "missing AC::CameraFollow3D"
    # Looking from astern along the bow, not at the flank of the boat.
    40.times { world.frame(1_f32 / 60) }
    camera[AC::Transform3D].position.x.should be > 763
    camera[AC::Transform3D].position.y.should be < 9
    camera[AC::Camera3D].vertical.should be >= 0.65
    tap_helm(world, Garnet::Input::Key::M)
    world.resource(AW::Journal).chart_open?.should be_true
    tap_helm(world, Garnet::Input::Key::F)
    state.course.try(&.destination).should eq(AW::BALOA)
    tap_helm(world, Garnet::Input::Key::F)
    state.course.should be_nil
    tap_helm(world, Garnet::Input::Key::M)
    world.resource(AW::Journal).chart_open?.should be_false
    world.resource(Garnet::SceneData::SceneManager).active_id.should eq(AW::ID)
    chart = world.resource(AW::State)
    chart.regions.should be_empty
    chart.focus.x.should be_close(743, 2)
    # Navigation marks stream near the course independently of the ports.
    marks = [] of Garnet::Entity
    world.query(AW::Landmark, AC::Transform3D) do |e, marker, tx|
      next unless marker.kind == :channel_light
      pos = tx.position
      (pos.x - chart.focus.x).abs.should be < 390
      pos.y.should be_close(AW::SEA, 1)
      marks << e
    end
    marks.size.should be >= 2
    marks.size.should be < 8
    initial_height = marks.first[AC::Transform3D].position.y
    15.times { world.frame(1_f32 / 60) }
    marks.first[AC::Transform3D].position.y.should_not eq(initial_height)
    tap_helm(world, Garnet::Input::Key::R)
    state.destination.should eq(AW::SOLIS)
    state.course.should be_nil
    tap_helm(world, Garnet::Input::Key::F)
    state.course.try(&.destination).should eq(AW::SOLIS)
    tap_helm(world, Garnet::Input::Key::R)
    state.course.try(&.destination).should eq(AW::BALOA)
    tap_helm(world, Garnet::Input::Key::F)
    state.course.should be_nil
    world.close
    loaded = slots.load("voyage")
    loaded.mode.should eq("sailing")
    loaded.tide_time.should be > initial.tide_time
    loaded.hull[0].should be_close(743, 2)
    loaded.player = {AW::CAVE.x, AW::CAVE.y, AW::CAVE.z}
    loaded.mode = "land"
    loaded.hull = {1_f32, AW::SEA, 31_f32}
    slots.save("voyage", loaded)
    world = voyage_world(storage)
    wait_for_map(world)
    book = world.resource(AW::Journal)
    book.discovered.should contain("grotto")
    tap_helm(world, Garnet::Input::Key::M)
    tap_helm(world, Garnet::Input::Key::Left)
    tap_helm(world, Garnet::Input::Key::Enter)
    book.pin.try(&.site.id).should eq("wood")
    book.chart_open?.should be_false
    roof = nil.as(Garnet::Entity?)
    world.query(AW::Landmark) { |e, part| roof = e if part.kind == :grotto_roof }
    (roof || fail "missing cave roof")[AC::Visibility].visible?.should be_false
    35.times { world.frame(1_f32 / 60) }
    view = world.first?(AC::CameraFollow3D).try(&.first) || fail "missing AC::CameraFollow3D"
    (view[AC::Transform3D].position - AW::CAVE).length.should be < 30
    book.discovered.should contain("solis")
    book.knots.should be_empty
    knot = world.first?(AW::Knot).try(&.first) || fail "missing AW::Knot"
    world.query(AW::Knot) { |entity, item| knot = entity if item.id == "grotto" }
    knot[AW::Knot].id.should eq("grotto")
    koa = world.first?(AC::CharacterController3D).try(&.first) || fail "missing AC::CharacterController3D"
    koa << AC::Transform3D.new(position: knot[AC::Transform3D].position + AV.new(0, 0, 1.2))
    4.times { world.frame(1_f32 / 60) }
    tap_helm(world, Garnet::Input::Key::E)
    book.knots.should eq(Set{"grotto"})
    world.close
    slots.load("voyage").knots.should eq(["grotto"])
    world = voyage_world(storage)
    wait_for_map(world)
    world.resource(AW::Journal).knots.should eq(Set{"grotto"})
    world.resource(AW::Journal).pin.try(&.site.id).should eq("wood")
    tap_helm(world, Garnet::Input::Key::M)
    tap_helm(world, Garnet::Input::Key::Enter)
    world.resource(AW::Journal).pin.should be_nil
    world.query(AW::Knot) do |entity, item|
      next unless item.id == "grotto"
      entity[AC::Visibility].visible?.should be_false
    end
  ensure
    world.try &.close
    dir.try { |path| FileUtils.rm_rf(path.to_s) }
  end

  it "resumes on a pier whose walk surface is built by a neighboring cell before accepting input" do
    dir = Path[Dir.tempdir] / "tideweave-#{Random::Secure.hex(8)}"
    storage = Garnet::Storage.new("tideweave-test", root: dir)
    slots = storage.saves(AW::Voyage, version: 1)
    record = AW::Voyage.new
    record.quality = "Low"
    dock = AW::BALOA.world(AW::BALOA.dock)
    record.player = {dock.x, dock.y, dock.z}
    slots.save("voyage", record)
    world = voyage_world(storage)
    koa = world.first?(AC::CharacterController3D).try(&.first) || fail "missing AC::CharacterController3D"
    limit = Time.instant + 30.seconds
    loop do
      world.frame(1_f32 / 60)
      (koa[AC::Transform3D].position - dock).length.should be < 0.08_f32
      world.resource(AT::Ocean::SwimState).in_water_mode?.should be_false
      break if world.resource(AW::State).ready?
      raise "unready landing" if Time.instant > limit
      sleep 2.milliseconds
    end
    world.resource(Garnet::Scene::CollisionWorld3D).sample_ground_y(world, dock.x, dock.z).should be_close(dock.y, 0.06)
    tap_helm(world, Garnet::Input::Key::M)
    tap_helm(world, Garnet::Input::Key::E)
    world.resource(AT::Ocean::SailingState).boarded?.should be_false
    tap_helm(world, Garnet::Input::Key::M)
    tap_helm(world, Garnet::Input::Key::E)
    world.resource(AT::Ocean::SailingState).boarded?.should be_true
  ensure
    world.try &.close
    dir.try { |path| FileUtils.rm_rf(path.to_s) }
  end

  it "preserves unrecognized save files and starts a playable, read-only session" do
    dir = Path[Dir.tempdir] / "tideweave-#{Random::Secure.hex(8)}"
    storage = Garnet::Storage.new("tideweave-test", root: dir)
    data = %({"version":7,"data":{"do_not_replace":true}})
    storage.write("saves/voyage.json", data)
    ledger = AW::Logbook.new(storage)
    ledger.restore.should be_nil
    ledger.error.should_not be_nil
    ledger.write(AW::Voyage.new)
    storage.read?("saves/voyage.json").should eq(data)
  ensure
    dir.try { |path| FileUtils.rm_rf(path.to_s) }
  end
end
