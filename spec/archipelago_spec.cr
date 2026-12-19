require "spec"
require "file_utils"
require "random/secure"
require "garnet-storage"
require "garnet-graphics-stb"
require "garnet-model-gltf"
require "garnet-behaviors"
require "garnet-engine/default_plugins"
require "../handlers"
require "../archipelago/navigation"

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

private def voyage_world(storage : Garnet::Storage? = nil, *, navigation = false) : Garnet::World
  world = Garnet::World.new
  world.add_resource(AT::GameFiles.catalog)
  world.add_plugins(Garnet::DefaultPlugins.headless(project_dir: File.expand_path("..", __DIR__)) do |registry|
    registry.register_all(AT)
  end)
  world.add_plugins(Garnet::Behaviors::Plugins.new)
  world.add_plugin(AT::Plugin.new)
  world.add_plugin(AW::Navigation.new) if navigation
  world.add_plugin(AW::Persistence.new(storage)) if storage
  world.resource(AT::Ocean::Simulation).apply_preset(AT::Ocean::QualityPreset::Low)
  world.frame(1_f32 / 60)
  world
end

private def visible_overlays(world, dt = 1_f32 / 60)
  queue = world.resource(Garnet::Scene::RenderQueue)
  queue.clear
  world.frame(dt)
  queue.entries.count { |entry| entry.layer == Garnet::Scene::RenderQueue::UI && !entry.drawing.empty? }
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

# Check the rendered quad after parent transforms, billboarding and the
# camera pass. A hull-aligned sprite can look fine from directly astern.
private def check_sailor_plane(world, boat, anchor)
  scene = Garnet::Scene.new
  camera = world.first?(AC::CameraFollow3D).try(&.first) || fail("no camera")
  character = boat.children.find(&.has_component?(AC::Flipbook3D)) || fail("no helm sprite")
  frame = scene.extract_3d(character, camera, Garnet::Graphics::RenderTarget.new(640, 360))
  frame.draws.size.should eq(1)
  quad = frame.draws.first.transform
  view = scene.camera_world_3d(camera).inverse_affine_3d? || fail("singular camera")
  {AV.new(1, 0, 0), AV.new(0, 1, 0)}.each do |axis|
    ((view * quad).transform_direction(axis) - axis).length.should be < 0.001_f32
  end
  sprite = character[AC::Flipbook3D]
  pose = AT::Paraw::Pose.new(sprite.row, sprite.frame)
  bottom = (sprite.pivot_y - pose.pivot / 72.0).to_f32 * sprite.height
  pivot = quad.transform_point(AV.new(0, bottom, 0))
  expected = scene.world_transform_3d(boat).transform_point(anchor)
  (pivot - expected).length.should be < 0.001_f32
end

private def tap_helm(world, key)
  devices = world.resource(Garnet::Input::Devices)
  devices.key(key, Garnet::Input::Transition::Press)
  world.frame(1_f32 / 60)
  devices.key(key, Garnet::Input::Transition::Release)
  world.frame(1_f32 / 60)
end

private def outrun_shark?(life, state, full)
  hunt = life.hunt || return false
  (full || hunt.gap < 9) && !hunt.phase.leave? && !hunt.charging? && state.storm < 0.35_f32
end

# Following the buoys is not a guarantee of a fast reach. If a shark
# still lines up a run, turn away under bare poles, coast past the
# intercept and use the course key to rejoin the marked passage.
private def evade_on_passage(world, state, hunt, evading)
  keys = world.resource(Garnet::Input::Devices).keyboard
  if hunt && hunt.charging?
    turn = hunt.side > 0 ? Garnet::Input::Key::A : Garnet::Input::Key::D
    steer = hunt.phase.line_up? && hunt.elapsed < 0.8_f32
    set_helm_key(world, turn, steer) if keys.held?(turn) != steer
    return true
  end
  if evading
    {Garnet::Input::Key::A, Garnet::Input::Key::D}.each do |key|
      set_helm_key(world, key, false) if keys.held?(key)
    end
    tap_helm(world, Garnet::Input::Key::F)
    state.course.should_not be_nil
  end
  false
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
  full = false
  evading = false
  # Six actual fixed Rapier steps per rendered frame. Passing this test
  # requires wind, thrust and rudder input in both directions.
  4800.times do |frame|
    # Raise sail to escape a pursuing shark in fair weather, then reef
    # before the next squall. Take the helm for a committed attack.
    evading = evade_on_passage(world, state, life.hunt, evading)
    run = outrun_shark?(life, state, full)
    if run != full
      set_helm_key(world, Garnet::Input::Key::LeftShift, run)
      full = run
    end
    world.frame(0.1_f32)
    state.full_sail?.should be_true if full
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
    break if !evading && state.course.nil?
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

private def launch_in_squall(world, yaw = -1.5707964_f32)
  state = world.resource(AT::Ocean::SailingState)
  boat = state.boat || fail("no paraw")
  sea = world.resource(AT::Ocean::Simulation)
  point = AV.new(800, AW::SEA, 120)
  state.launch_yaw = yaw
  sea.set_focus(point.x, point.z)
  # Approach a breaking group with enough time to set the sail. At
  # (800, 120) the first crest now crosses the hull at about 114.2 s.
  sea.restore_tide(113.35)
  plugin = world.plugin(Garnet::Physics3D::Scene::Plugin)
  physics = plugin.physics(boat)
  hull = plugin.body?(boat) || fail("no hull")
  physics.teleport(hull, point, Garnet::Math::Quaternion.axis_angle(AV.new(0, 1, 0), yaw))
  physics.velocity(hull, AV.new)
  physics.angular_velocity(hull, AV.new)
  AT::Ocean::BuoyancyAndSailingPlugin.board_boat(world).should be_true
  3.times { world.frame(1_f32 / 60) }
  {state, physics, hull}
end

private def set_helm_key(world, key, down = true)
  world.resource(Garnet::Input::Devices).key(key, down ? Garnet::Input::Transition::Press : Garnet::Input::Transition::Release)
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

  it "rolls a broadside paraw under full canvas and holds the inverted hull for rescue" do
    world = voyage_world
    state, physics, hull = launch_in_squall(world)
    set_helm_key(world, Garnet::Input::Key::W)
    set_helm_key(world, Garnet::Input::Key::LeftShift)
    heel = [] of Float32
    boat = state.boat || fail("no boat")
    observed = false
    600.times do
      world.frame(1_f32 / 60)
      heel << state.heel_degrees.abs.to_f32
      if !observed && heel.last > 55 && state.boarded?
        check_sailor_plane(world, boat, AV.new(0, 0.897, 0.91))
        observed = true
      end
      break unless state.boarded?
    end
    observed.should be_true
    state.boarded?.should be_false
    # Koa and the topsides should be visibly out of balance for a
    # moment before the mast hits the water, even at the steepest lip.
    heel.count { |degrees| 25 < degrees < 90 }.should be >= 28
    heel.each_cons_pair { |a, b| (b - a).abs.should be < 4.0 }
    state.course.should be_nil
    world.resource(AT::Ocean::SwimState).swimming?.should be_true
    120.times { world.frame(0.05_f32) }
    physics.pose(hull).orientation.rotate(AV.new(0, 1, 0)).y.should be < -0.75_f32
    AT::Ocean::BuoyancyAndSailingPlugin.board_boat(world).should be_false
  ensure
    world.try &.close
  end

  it "can take breakers bow first and can cross them under reduced sail" do
    {0_f32, -1.5707964_f32}.each do |yaw|
      world = voyage_world
      state, physics, hull = launch_in_squall(world, yaw)
      set_helm_key(world, Garnet::Input::Key::W)
      set_helm_key(world, Garnet::Input::Key::LeftShift) if yaw.zero?
      200.times do
        world.frame(0.05_f32)
        physics.pose(hull).orientation.rotate(AV.new(0, 1, 0)).y.should be > 0.2_f32
      end
      state.boarded?.should be_true
    ensure
      world.try &.close
    end
  end

  it "requires a climb, a rope, a crossing to the opposite side and a sustained lean before reboarding" do
    world = voyage_world
    state, physics, hull = launch_in_squall(world)
    set_helm_key(world, Garnet::Input::Key::W)
    set_helm_key(world, Garnet::Input::Key::LeftShift)
    200.times do
      world.frame(0.05_f32)
      break unless state.boarded?
    end
    state.boarded?.should be_false
    set_helm_key(world, Garnet::Input::Key::W, false)
    set_helm_key(world, Garnet::Input::Key::LeftShift, false)
    24.times { world.frame(0.05_f32) }
    swim = world.resource(AT::Ocean::SwimState)
    koa = world.first?(AC::CharacterController3D).try(&.first) || fail("no Koa")
    boat = state.boat || fail("no paraw")
    sprite = boat.children.find(&.has_component?(AC::Flipbook3D)) || fail("no sailing flipbook")
    tap_helm(world, Garnet::Input::Key::E)
    swim.climbing?.should be_true
    koa[AC::Flipbook3D].texture_asset.should eq("char_koa_climb.png")
    koa[AC::Billboard3D].upright?.should be_false
    15.times do
      world.frame(0.05_f32)
      sprite[AC::Visibility].visible?.should eq(state.righting.on_keel?)
      koa[AC::Visibility].visible?.should eq(!state.righting.on_keel?)
    end
    swim.in_water_mode?.should be_false
    state.boarded?.should be_false
    state.righting.stage.keel?.should be_true
    sprite[AC::Flipbook3D].row.should eq(AT::Paraw::Pose::BALANCE)
    dir = state.righting.side > 0 ? Garnet::Input::Key::A : Garnet::Input::Key::D
    wrong = dir.a? ? Garnet::Input::Key::D : Garnet::Input::Key::A
    set_helm_key(world, dir)
    set_helm_key(world, Garnet::Input::Key::Space)
    45.times { world.frame(0.05_f32) }
    state.righting.stage.keel?.should be_true
    set_helm_key(world, dir, false)
    set_helm_key(world, wrong)
    tap_helm(world, Garnet::Input::Key::E)
    42.times { world.frame(0.05_f32) }
    state.righting.stage.rope?.should be_true
    sprite[AC::Flipbook3D].row.should eq(AT::Paraw::Pose::WALK)
    physics.pose(hull).orientation.rotate(AV.new(0, 1, 0)).y.should be < -0.70_f32
    set_helm_key(world, wrong, false)
    set_helm_key(world, Garnet::Input::Key::Space, false)
    set_helm_key(world, dir)
    35.times { world.frame(0.05_f32) }
    set_helm_key(world, dir, false)
    state.righting.stage.rope?.should be_true
    physics.pose(hull).orientation.rotate(AV.new(0, 1, 0)).y.should be < -0.70_f32
    set_helm_key(world, Garnet::Input::Key::Space)
    4.times { world.frame(0.05_f32) }
    state.righting.stage.rope?.should be_true
    sprite[AC::Flipbook3D].row.should eq(AT::Paraw::Pose::LEAN)
    sprite[AC::Flipbook3D].frame.should be > 0
    check_sailor_plane(world, boat, state.righting.foot)
    80.times do
      world.frame(0.05_f32)
      break unless state.righting.inverted?
    end
    set_helm_key(world, Garnet::Input::Key::Space, false)
    state.righting.inverted?.should be_false
    swim.swimming?.should be_true
    koa[AC::Visibility].visible?.should be_true
    sprite[AC::Visibility].visible?.should be_false
    koa[AC::Flipbook3D].texture_asset.should eq("char_koa_swim.png")
    22.times { world.frame(0.05_f32) }
    physics.pose(hull).orientation.rotate(AV.new(0, 1, 0)).y.should be > 0.6_f32
    tap_helm(world, Garnet::Input::Key::E)
    14.times { world.frame(0.05_f32) }
    state.boarded?.should be_true
    swim.in_water_mode?.should be_false
  ensure
    world.try &.close
  end

  it "resumes on the inverted hull with the rope across, then lets Koa bail out and climb back" do
    dir = Path[Dir.tempdir] / "tideweave-#{Random::Secure.hex(8)}"
    storage = Garnet::Storage.new("tideweave-test", root: dir)
    initial = AW::Voyage.new
    initial.player = initial.hull = {830_f32, 0.4_f32, 126_f32}
    initial.mode = "rope"
    initial.yaw = 1.46_f32
    initial.quality = "Low"
    initial.knots = ["wood"]
    json = JSON.parse(initial.to_json).as_h
    json["capsized"] = JSON::Any.new(true)
    json["side"] = JSON::Any.new(-1.0)
    json["crossing"] = JSON::Any.new(1.0)
    json["sheet"] = JSON::Any.new(46.0)
    record = AW::Voyage.from_json(json.to_json)
    record.valid?.should be_true
    storage.saves(AW::Voyage, version: 1).save("voyage", record)
    world = voyage_world(storage, navigation: true)
    wait_for_map(world)
    world.resource(Garnet::Scene::Screen).resize(1280, 720)
    helm = world.resource(AT::Ocean::SailingState)
    helm.rig.sheet.should be_close(46, 0.01)
    helm.righting.taut?.should be_true
    helm.righting.side.should eq(-1_f32)
    helm.boarded?.should be_false
    helm.heel_degrees.abs.should be > 140
    16.times { visible_overlays(world, 0.05_f32) }
    visible_overlays(world).should eq(1)
    set_helm_key(world, Garnet::Input::Key::Space)
    visible_overlays(world).should eq(0)
    set_helm_key(world, Garnet::Input::Key::Space, false)
    visible_overlays(world).should eq(0)
    eye = world.first?(AC::CameraFollow3D, AC::Transform3D).try(&.[2].position) || fail("no camera")
    (eye - world.resource(AW::State).focus).length.should be < 15_f32
    book = world.resource(AW::Journal)
    snapshot = AW::Voyage.capture(world, book) || fail("no saved voyage")
    snapshot.mode.should eq("rope")
    snapshot.valid?.should be_true
    tap_helm(world, Garnet::Input::Key::G)
    16.times { visible_overlays(world, 0.05_f32) }
    helm.righting.stage.overboard?.should be_true
    world.resource(AT::Ocean::SwimState).swimming?.should be_true
    visible_overlays(world).should eq(1)
    world.count(AC::FloatingPopup).should eq(0)
    tap_helm(world, Garnet::Input::Key::Space)
    visible_overlays(world).should eq(0)
    16.times { visible_overlays(world, 0.05_f32) }
    helm.righting.stage.keel?.should be_true
    book.knots.should contain("wood")
    json["crossing"] = JSON::Any.new(1.2)
    AW::Voyage.from_json(json.to_json).valid?.should be_false
    json["crossing"] = JSON::Any.new(0.5)
    json["capsized"] = JSON::Any.new(false)
    AW::Voyage.from_json(json.to_json).valid?.should be_false
  ensure
    world.try &.close
    FileUtils.rm_rf(dir) if dir
  end

  it "carries shark pursuit past a dive overboard and returns a lost swimmer and boat to the last pier" do
    world = voyage_world
    helm, physics, hull = launch_in_squall(world)
    sea = world.resource(AT::Ocean::Simulation)
    sea.restore_tide(30.0)
    wildlife = world.resource(AW::SeaLife)
    here = physics.pose(hull).position
    book = world.resource(AW::Journal)
    book.knots << "marsh"
    2000.times do
      wildlife.update(world, world.resource(AW::State).root, sea, here, helm.heading, 5_f32, 0.05_f32)
      break if wildlife.members.first?.try(&.kind) == :shark
    end
    shark = wildlife.members.first
    shark.kind.should eq(:shark)
    tap_helm(world, Garnet::Input::Key::G)
    world.resource(AT::Ocean::SwimState).swimming?.should be_true
    offset = world.resource(AT::Ocean::SwimState).position - here
    offset.dot(AV.new(::Math.cos(helm.heading), 0, -::Math.sin(helm.heading))).should be > 2.55_f32
    wildlife.members.first?.try(&.kind).should eq(:shark)
    240.times { world.frame(0.05_f32) }
    snapshot = AW::Voyage.capture(world, book) || fail("no loss record")
    snapshot.mode.should eq("lost")
    snapshot.valid?.should be_true
    tap_helm(world, Garnet::Input::Key::Enter)
    wait_for_map(world)
    koa = world.first?(AC::CharacterController3D).try(&.first) || fail("no Koa")
    (koa[AC::Transform3D].position - AW::BALOA.dock).length.should be < 0.55_f32
    AW::Course.range(physics.pose(hull).position, AW::BALOA.berth).should be < 0.5_f32
    world.resource(AT::Ocean::SwimState).in_water_mode?.should be_false
    book.knots.should contain("marsh")
    wildlife.members.size.should eq(0)
    tap_helm(world, Garnet::Input::Key::E)
    helm.boarded?.should be_true
  ensure
    world.try &.close
  end

  it "escapes a pursuit by setting full sail on a reach or turning the actual rudder on the warning" do
    {true, false}.each do |full|
      world = voyage_world
      helm, physics, hull = launch_in_squall(world)
      sea = world.resource(AT::Ocean::Simulation)
      sea.restore_tide(33.0)
      life = world.resource(AW::SeaLife)
      life.resume = AW::SharkTrail.new(801_f32, 126.5_f32, 1_f32, 0, 25_f32)
      set_helm_key(world, Garnet::Input::Key::W)
      set_helm_key(world, Garnet::Input::Key::LeftShift) if full
      turn = nil
      peak = 0_f32
      dodges = 0
      disengaged = false
      450.times do |i|
        world.frame(0.05_f32)
        chase = life.hunt || break
        peak = {peak, helm.speed}.max
        chase.hits.should eq(0)
        dodges = chase.dodges
        if chase.phase.leave?
          disengaged = true
          break
        end
        # Read the same wind or charge cue the player sees at 5 Hz.
        next unless i % 4 == 0
        target = if full
                   if helm.rig.bearing < -119
                     Garnet::Input::Key::A
                   elsif helm.rig.bearing > -103
                     Garnet::Input::Key::D
                   end
                 elsif chase.phase.line_up?
                   chase.side > 0 ? Garnet::Input::Key::A : Garnet::Input::Key::D
                 end
        next if turn == target
        if key = turn
          set_helm_key(world, key, false)
        end
        set_helm_key(world, target) if target
        turn = target
      end
      disengaged.should be_true
      helm.boarded?.should be_true
      physics.pose(hull).orientation.rotate(AV.new(0, 1, 0)).y.should be > 0.6_f32
      if full
        peak.should be > AW::SharkHunt::PACE
      else
        dodges.should be >= 1
      end
    ensure
      world.try &.close
    end
  end

  it "keeps the world clear on foot, shows the chart only on request and lets a pier hint expire" do
    world = voyage_world(navigation: true)
    wait_for_map(world)
    world.resource(Garnet::Scene::Screen).resize(1280, 720)
    visible_overlays(world).should eq(0)
    book = world.resource(AW::Journal)
    book.chart_open = true
    visible_overlays(world).should eq(1)
    book.toggle_pin
    visible_overlays(world).should eq(0)
    koa = world.first?(AC::CharacterController3D).try(&.first) || fail("no Koa")
    koa << AC::Transform3D.new(position: AW::BALOA.dock)
    4.times { visible_overlays(world, 0.05_f32) }
    visible_overlays(world).should eq(1)
    72.times { visible_overlays(world, 0.05_f32) }
    visible_overlays(world).should eq(0)
    world.resource(Garnet::Scene::Screen).resize(800, 500)
    visible_overlays(world).should eq(0)
    tap_helm(world, Garnet::Input::Key::E)
    world.resource(AT::Ocean::SailingState).boarded?.should be_true
    visible_overlays(world).should eq(0)
    tap_helm(world, Garnet::Input::Key::G)
    world.resource(AT::Ocean::SailingState).boarded?.should be_false
    visible_overlays(world).should eq(0)
  ensure
    world.try &.close
  end

  it "replaces an interaction hint with the spoken line without a second floating callout" do
    world = voyage_world(navigation: true)
    wait_for_map(world)
    world.resource(Garnet::Scene::Screen).resize(1280, 720)
    koa = world.first?(AC::CharacterController3D).try(&.first) || fail("no Koa")
    koa << AC::Transform3D.new(position: AV.new(4.5, 0.4, 8.5))
    8.times { visible_overlays(world, 0.05_f32) }
    visible_overlays(world).should eq(1)
    tap_helm(world, Garnet::Input::Key::E)
    world.resource(AT::DialogueLog).last_speaker.should eq("Lola Maren")
    world.resource(AW::Journal).notice.should contain("The reef sings")
    visible_overlays(world).should eq(1)
    world.count(AC::FloatingPopup).should eq(0)
    95.times { visible_overlays(world, 0.05_f32) }
    visible_overlays(world).should eq(0)
  ensure
    world.try &.close
  end

  it "keeps the sea in view when trimming, crossing a crest and closing the chart" do
    world = voyage_world(navigation: true)
    helm, _, _ = launch_in_squall(world)
    world.resource(Garnet::Scene::Screen).resize(1280, 720)
    set_helm_key(world, Garnet::Input::Key::W)
    set_helm_key(world, Garnet::Input::Key::Z)
    crest = false
    48.times do
      visible_overlays(world).should eq(0)
      crest ||= !helm.crest.nil?
    end
    crest.should be_true
    book = world.resource(AW::Journal)
    book.chart_open = true
    visible_overlays(world).should eq(1)
    book.chart_open = false
    visible_overlays(world).should eq(0)
    helm.boarded?.should be_true
  ensure
    world.try &.close
  end

  it "brings the helm back into view before an attack can land while reading the chart" do
    world = voyage_world(navigation: true)
    helm, _, _ = launch_in_squall(world)
    world.resource(Garnet::Scene::Screen).resize(1280, 720)
    world.resource(AT::Ocean::Simulation).restore_tide(33.0)
    life = world.resource(AW::SeaLife)
    life.resume = AW::SharkTrail.new(801_f32, 126.5_f32, 1_f32, 0, 25_f32)
    book = world.resource(AW::Journal)
    book.chart_open = true
    90.times do
      visible_overlays(world, 0.05_f32)
      break if life.hunt.try(&.charging?)
    end
    helm.boarded?.should be_true
    life.hunt.try(&.phase.line_up?).should be_true
    book.chart_open?.should be_false
    visible_overlays(world).should eq(0)
    set_helm_key(world, Garnet::Input::Key::A)
    world.frame(0.05_f32)
    helm.steer.should_not eq(0)
  ensure
    world.try &.close
  end

  it "transfers a series of undefended side strikes to the actual hull until Koa is overboard" do
    world = voyage_world
    helm, physics, hull = launch_in_squall(world)
    sea = world.resource(AT::Ocean::Simulation)
    sea.restore_tide(30.0)
    wildlife = world.resource(AW::SeaLife)
    here = physics.pose(hull).position
    2000.times do
      wildlife.update(world, world.resource(AW::State).root, sea, here, helm.heading, 5_f32, 0.05_f32)
      break if wildlife.members.first?.try(&.kind) == :shark
    end
    560.times do
      world.frame(0.05_f32)
      break if helm.righting.inverted?
    end
    helm.righting.inverted?.should be_true
    world.resource(AT::Ocean::SwimState).swimming?.should be_true
    16.times { world.frame(0.05_f32) }
    tap_helm(world, Garnet::Input::Key::E)
    120.times { world.frame(0.05_f32) }
    helm.righting.on_keel?.should be_true
    AW::Voyage.capture(world, world.resource(AW::Journal)).try(&.mode).should eq("keel")
  ensure
    world.try &.close
  end

  it "reloads a live shark by position, renews the warning and does not forget the home port on reversing course" do
    dir = Path[Dir.tempdir] / "tideweave-#{Random::Secure.hex(8)}"
    storage = Garnet::Storage.new("tideweave-test", root: dir)
    initial = AW::Voyage.new
    initial.player = initial.hull = {842_f32, 0_f32, 120_f32}
    initial.mode = "sailing"
    initial.yaw = -1.5707964_f32
    initial.quality = "Low"
    json = JSON.parse(initial.to_json).as_h
    json["last_port"] = JSON::Any.new("solis")
    json["shark"] = JSON.parse(%({"x":843.0,"z":126.5,"side":1.0,"hits":1,"remaining":18.0}))
    record = AW::Voyage.from_json(json.to_json)
    record.valid?.should be_true
    storage.saves(AW::Voyage, version: 1).save("voyage", record)
    world = voyage_world(storage)
    # Inspect the restored chase on the simulation clock. Waiting for
    # all distant scenery jobs can advance the shark past its warning.
    6.times { world.frame(1_f32 / 60) }
    life = world.resource(AW::SeaLife)
    life.members.size.should eq(1)
    animal = life.members.first
    AW::Course.range(animal.position, AV.new(843, 0, 126.5)).should be < 2
    life.hunt.try(&.hits).should eq(1)
    life.hunt.try(&.phase.stalk?).should be_true
    tap_helm(world, Garnet::Input::Key::R)
    helm = world.resource(AT::Ocean::SailingState)
    helm.last_port.should eq(AW::SOLIS)
    capture = AW::Voyage.capture(world, world.resource(AW::Journal)) || fail("missing encounter")
    remaining = capture.shark.try(&.remaining) || fail("no pursuit saved")
    remaining.should be_close(18 - capture.tide_time, 0.15)
    72.times { world.frame(0.05_f32) }
    life.hunt.try(&.phase.line_up?).should be_true
    life.hunt.try(&.hits).should eq(1)
    tap_helm(world, Garnet::Input::Key::G)
    120.times { world.frame(0.05_f32) }
    helm.lost?.should be_true
    tap_helm(world, Garnet::Input::Key::Enter)
    wait_for_map(world)
    boat = helm.boat || fail("no boat")
    AW::Course.range(Garnet::Scene.new.world_position_3d(boat), AW::SOLIS.world(AW::SOLIS.berth)).should be < 0.6_f32
    helm.destination.should eq(AW::BALOA)
  ensure
    world.try &.close
    FileUtils.rm_rf(dir) if dir
  end

  it "plays the same authored hand sockets in the editor and the live righting rig" do
    world = Garnet::World.new
    library = world.add_resource(Garnet::SceneData::AnimationLibrary.new)
    Dir.glob(File.join(AT::GameFiles::ROOT, "animations", "koa_*.anim.json")).each do |file|
      clip = Garnet::Animation::PropertyClip.from_json(File.read(file))
      library.register_clip("anim.#{clip.name}", clip)
      sheet = clip.sprite || fail "missing sprite"
      next unless sheet.texture == AT::Paraw::Crew::SHEET
      sheet.frames.each do |frame|
        pose = AT::Paraw::Pose.new(sheet.directions["right"].row, frame.column)
        frame.anchors["hand"].should eq(pose.grip.map { |v| v / 72.0 })
        frame.anchors["helm"].should eq(pose.tiller.map { |v| v / 72.0 })
      end
    end
    clip = library.clip?("anim.koa_pickup") || fail "pickup"
    sheet = clip.sprite || fail "sheet"
    sheet.frames[3].anchors["hand"] = {0.2, 0.3}
    library.register_clip("anim.koa_pickup", Garnet::Animation::PropertyClip.from_json(clip.to_json))
    {-1_f32, 1_f32}.each do |side|
      actor = world.spawn(AC::Transform3D.new, AC::Visibility.new(false), AT::Paraw::Crew.sprite)
      crew = AT::Paraw::Crew.new
      helm = AT::Ocean::SailingState.new
      rope = helm.righting
      rope.capsize(side)
      rope.climb
      crew.update(actor, helm, AV.new, 0_f32, Garnet::Math::Mat4.identity)
      rope.grab
      crew.update(actor, helm, AV.new, 0.1_f32, Garnet::Math::Mat4.identity)
      crew.update(actor, helm, AV.new, 0.31_f32, Garnet::Math::Mat4.identity)
      actor[AC::Flipbook3D].frame.should eq(3)
      actor[AC::Flipbook3D].flip_x?.should eq(side < 0)
      (crew.grip - rope.foot).x.should be_close(-side * 0.3 * AT::Paraw::Crew::WIDTH, 0.0001)
      (crew.grip - rope.foot).y.should be_close((64 / 72.0 - 0.3) * AT::Paraw::Crew::HEIGHT, 0.0001)
    end
  ensure
    world.try &.close
  end

  it "anchors the tiller, sheet and rope to visible pixels in every held pose" do
    path = File.join(AT::GameFiles::ROOT, "assets", AT::Paraw::Crew::SHEET)
    sheet = File.open(path) { |io| Garnet::Graphics::STBDecoder.new.decode(io) }
    cell = AT::Paraw::Pose::SIZE
    sprite = AT::Paraw::Crew.sprite
    sheet.width.should eq(sprite.columns * cell)
    sheet.height.should eq(sprite.rows * cell)
    pixels = sheet.bytes
    sprite.rows.times do |row|
      sprite.columns.times do |frame|
        pose = AT::Paraw::Pose.new(row, frame)
        alpha = ->(x : Int32, y : Int32) {
          pixels[(row * cell + y) * sheet.row_stride + 4 * (frame * cell + x) + 3]
        }
        cell.times.any? { |x| alpha.call(x, pose.pivot) == 255 }.should be_true
        next if row == AT::Paraw::Pose::BALANCE
        {pose.grip, pose.tiller}.each { |point| alpha.call(*point).should eq(255) }
      end
    end
  end

  it "keeps both hands on the inboard side of the feet when leaning out on either rail" do
    world = Garnet::World.new
    screen = Garnet::Math::Mat4.identity.rotate_z(Math::PI.to_f32)
    actor = world.spawn(AC::Transform3D.new, AC::Visibility.new(false), AT::Paraw::Crew.sprite)
    crew = AT::Paraw::Crew.new
    helm = AT::Ocean::SailingState.new
    rope = helm.righting
    {-1_f32, 1_f32}.each do |side|
      rope.capsize(side)
      rope.climb
      rope.grab
      rope.move = -side
      rope.brace = true
      54.times { rope.leverage(0.05_f32) }
      rope.lean.should eq(1_f32)
      crew.update(actor, helm, AV.new, 0_f32, screen)
      sprite = actor[AC::Flipbook3D]
      sprite.texture_asset.should eq("char_koa_sail.png")
      sprite.flip_x?.should eq(side < 0)
      sprite.frame.should eq(7)
      (crew.grip - crew.tiller).length.should be < 0.18_f32
      {crew.grip, crew.tiller}.each do |hand|
        ((rope.foot.x - hand.x) * side).should be > 0.10_f32
        (rope.foot.y - hand.y).should be > 0.9_f32
      end
    end
  ensure
    world.try &.close
  end

  it "faces the knot, bends to it and raises it with both hands before walking backwards" do
    world = Garnet::World.new
    screen = Garnet::Math::Mat4.identity.rotate_z(Math::PI.to_f32)
    {-1_f32, 1_f32}.each do |side|
      actor = world.spawn(AC::Transform3D.new, AC::Visibility.new(false), AT::Paraw::Crew.sprite)
      crew = AT::Paraw::Crew.new
      helm = AT::Ocean::SailingState.new
      rope = helm.righting
      rope.capsize(side)
      rope.climb
      crew.update(actor, helm, AV.new, 0_f32, screen)
      actor[AC::Flipbook3D].flip_x?.should eq(side > 0)
      rope.grab
      crew.update(actor, helm, AV.new, 0.1_f32, screen)
      crew.update(actor, helm, AV.new, 0.31_f32, screen)
      (crew.grip - AV.new(0, -0.18, 0.32)).length.should be < 0.04_f32
      crew.update(actor, helm, AV.new, 0.7_f32, screen)
      (rope.foot.y - crew.grip.y).should be > 1_f32
      actor[AC::Flipbook3D].flip_x?.should eq(side < 0)
      actor[AC::Flipbook3D].row.should eq(AT::Paraw::Pose::WALK)
    end
  ensure
    world.try &.close
  end

  it "keeps Koa a lit pixel sprite while sitting, trimming and stepping ashore" do
    world = voyage_world
    wait_for_map(world)
    boat = world.resource(AT::Ocean::SailingState).boat || fail("no boat")
    koa = world.first?(AC::CharacterController3D).try(&.first) || fail("no Koa")
    AT::Ocean::BuoyancyAndSailingPlugin.board_boat(world)
    18.times do
      world.frame(1_f32 / 60)
      check_sailor_plane(world, boat, AV.new(0, 0.897, 0.91))
    end
    crew = boat.children.find(&.has_component?(AC::Flipbook3D)) || fail("missing crew sprite")
    crew[AC::Visibility].visible?.should be_true
    koa[AC::Visibility].visible?.should be_false
    seated = crew[AC::Flipbook3D]
    seated.texture_asset.should eq("char_koa_sail.png")
    seated.height.should eq(koa[AC::Flipbook3D].height)
    seated.width.should eq(koa[AC::Flipbook3D].width)
    crew[AC::Drawables3D].size.should eq(1)
    crew[AC::Drawables3D].each do |sprite|
      sprite.skin.should be_nil
      sprite.mesh.positions.to_a.size.should eq(12)
      sprite.material.alpha.cutout?.should be_true
      sprite.material.sampler.mag.nearest?.should be_true
      sprite.material.texture.should_not be_nil
    end
    set_helm_key(world, Garnet::Input::Key::Z)
    15.times { world.frame(1_f32 / 60) }
    crew[AC::Flipbook3D].uv_bounds.should_not eq(seated.uv_bounds)
    u, _, _, v = crew[AC::Flipbook3D].uv_bounds
    crew[AC::Drawables3D].each do |sprite|
      sprite.mesh.uvs.try(&.to_a.first(2)).should eq([u, v])
    end
    set_helm_key(world, Garnet::Input::Key::A)
    world.frame(1_f32 / 60)
    crew[AC::Flipbook3D].row.should eq(2)
    set_helm_key(world, Garnet::Input::Key::A, false)
    set_helm_key(world, Garnet::Input::Key::D)
    world.frame(1_f32 / 60)
    crew[AC::Flipbook3D].row.should eq(0)
    set_helm_key(world, Garnet::Input::Key::G)
    world.frame(1_f32 / 60)
    crew[AC::Visibility].visible?.should be_false
    koa[AC::Visibility].visible?.should be_true
    koa[AC::Flipbook3D].texture_asset.should eq("char_koa_walk.png")
  ensure
    world.try &.close
  end

  it "skins only the sail, which reefs, fills and swings under sheet control" do
    world = voyage_world
    helm = world.resource(AT::Ocean::SailingState)
    boat = helm.boat || fail("no boat")
    koa = world.first?(AC::CharacterController3D).try(&.first) || fail("no Koa")
    AT::Ocean::BuoyancyAndSailingPlugin.board_boat(world)
    6.times { world.frame(1_f32 / 60) }
    koa[AC::Visibility].visible?.should be_false
    shapes = -> {
      meshes = [] of Array(AV)
      boat.children.each do |part|
        next unless draws = part[AC::Drawables3D]?
        draws.each do |draw|
          next unless pose = draw.skin
          positions = draw.mesh.positions.to_a
          pose.deform!(positions)
          points = [] of AV
          positions.each_slice(3) { |vertex| points << draw.transform.transform_point(AV.new(vertex[0], vertex[1], vertex[2])) }
          points.all?(&.finite?).should be_true
          meshes << points
        end
      end
      meshes
    }
    reefed = shapes.call
    reefed.size.should eq(1)
    reefed.max_of(&.max_of(&.y)).should be < 3.4
    set_helm_key(world, Garnet::Input::Key::W)
    set_helm_key(world, Garnet::Input::Key::LeftShift)
    36.times { world.frame(1_f32 / 60) }
    full = shapes.call
    full.max_of(&.max_of(&.y)).should be > 5.4
    full.size.should eq(1)
    set_helm_key(world, Garnet::Input::Key::X)
    25.times { world.frame(1_f32 / 60) }
    eased = shapes.call
    (eased.max_of(&.max_of(&.x)) - full.max_of(&.max_of(&.x))).abs.should be > 0.4
    AT::Ocean::BuoyancyAndSailingPlugin.toggle_board(world)
    2.times { world.frame(1_f32 / 60) }
    koa[AC::Visibility].visible?.should be_true
    shapes.call.size.should eq(1)
  ensure
    world.try &.close
  end

  it "blends the fog into the sky above the horizon only during rain" do
    world = voyage_world
    launch_in_squall(world)
    bank = nil
    world.query(AC::Drawables3D) do |entity, draws|
      draws.each do |draw|
        next if draw.skin || !draw.material.unlit? || !draw.material.alpha.blend?
        next unless colors = draw.mesh.colors
        next unless draw.mesh.positions.to_a.max > 100
        opacity = colors.to_a.each_slice(4).map(&.last).to_a
        opacity.min.should eq(0)
        opacity.max.should eq(1)
        opacity.any? { |a| 0.1 < a < 0.9 }.should be_true
        bank = entity
      end
    end
    mist = bank || fail("missing soft edge between the storm and sky")
    world.resource(AT::Ocean::Simulation).restore_tide(36.0)
    5.times { world.frame(1_f32 / 60) }
    mist[AC::Visibility].visible?.should be_false
  ensure
    world.try &.close
  end

  it "dims the sky, shortens visibility in rain and restores the current light preset at the edge of the squall" do
    world = voyage_world
    launch_in_squall(world)
    sea = world.resource(AT::Ocean::Simulation)
    chart = world.resource(AW::State)
    root = chart.root || fail("no island root")
    lens = world.first?(AC::PostProcess3D).try(&.first) || fail("no camera")
    weather = world.resource(Garnet::Scene::AtmosphereController)
    original = weather.current_interpolated || fail("no lighting")
    storm = root[AC::Environment3D].environment
    (storm.fog || fail("missing storm fog")).density.should be > original.fog_density * 3
    lens[AC::PostProcess3D].skybox_tint.red.should be < original.skybox_tint.red * 0.75_f32
    sun = node_in_world(world, "sun") || fail("no sun")
    sun[AC::Light3D].light.intensity.should be < original.sun_intensity * 0.6_f32
    # Effects should be recomputed against the authored preset each tick.
    10.times { world.frame(1_f32 / 60) }
    sun[AC::Light3D].light.intensity.should be > original.sun_intensity * 0.10_f32
    sea.restore_tide(36.0)
    5.times { world.frame(1_f32 / 60) }
    restored = root[AC::Environment3D].environment
    (restored.fog || fail("missing fair weather fog")).density.should be_close(original.fog_density, 0.00001)
    sun[AC::Light3D].light.intensity.should be_close(original.sun_intensity, 0.001)
    lens[AC::PostProcess3D].skybox_tint.should eq(original.skybox_tint)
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
      buoy = e[AW::FloatOnWater]
      pos.y.should be_close(sea.sample_for_body(pos.x, pos.z, buoy.radius).height + buoy.lift, 0.001)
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

  it "loads each sailing practice voyage with the intended hazard and crew state" do
    %w[wind storm recovery shark].each do |name|
      dir = Path[Dir.tempdir] / "tideweave-#{Random::Secure.hex(8)}"
      storage = Garnet::Storage.new("tideweave-practice", root: dir)
      Dir.mkdir_p(dir / "saves")
      File.copy(File.expand_path("../tools/trials/#{name}.json", __DIR__), dir / "saves" / "voyage.json")
      data = AW::Logbook.new(storage).restore || fail("unreadable #{name} voyage")
      world = voyage_world(storage)
      12.times { world.frame(1_f32 / 60) }
      helm = world.resource(AT::Ocean::SailingState)
      helm.boarded?.should eq(name != "recovery")
      helm.righting.inverted?.should eq(name == "recovery")
      world.resource(AT::Ocean::SwimState).swimming?.should eq(name == "recovery")
      (helm.storm > 0.60_f32).should eq(name == "storm")
      (!!world.resource(AW::SeaLife).hunt).should eq(name == "shark")
      data.last_port.should eq("baloa")
      data.destination.should eq("solis")
    ensure
      world.try &.close
      FileUtils.rm_rf(dir) if dir
    end
  end

  it "shows the approaching high crest in the storm trial in time to save the paraw by reefing" do
    {false, true}.each do |reef|
      dir = Path[Dir.tempdir] / "tideweave-#{Random::Secure.hex(8)}"
      storage = Garnet::Storage.new("tideweave-practice", root: dir)
      Dir.mkdir_p(dir / "saves")
      File.copy(File.expand_path("../tools/trials/storm.json", __DIR__), dir / "saves" / "voyage.json")
      world = voyage_world(storage)
      helm = world.resource(AT::Ocean::SailingState)
      32.times { world.frame(1_f32 / 60) }
      set_helm_key(world, Garnet::Input::Key::W)
      set_helm_key(world, Garnet::Input::Key::LeftShift)
      41.times { world.frame(1_f32 / 60) }
      lip = helm.crest || fail("crest was not signalled")
      lip.side.should eq(-1)
      lip.height.should be > 1.8
      lip.eta.should be > 0.50
      helm.heel_degrees.abs.should be < 40
      set_helm_key(world, Garnet::Input::Key::LeftShift, false) if reef
      180.times do
        world.frame(1_f32 / 60)
        break if helm.righting.inverted?
      end
      helm.righting.inverted?.should eq(!reef)
      helm.boarded?.should eq(reef)
    ensure
      world.try &.close
      FileUtils.rm_rf(dir) if dir
    end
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
    world = voyage_world(storage, navigation: true)
    wait_for_map(world)
    book = world.resource(AW::Journal)
    book.read_only?.should be_true
    book.notice.should contain("Unable to save")
    # Slow streaming can consume more than five simulated seconds before
    # the game has a drawable surface. The player still needs the warning.
    screen = world.resource(Garnet::Scene::Screen)
    screen.resize(0, 0)
    105.times { world.frame(0.05_f32) }
    screen.resize(1280, 720)
    visible_overlays(world).should eq(1)
    90.times { visible_overlays(world, 0.05_f32) }
    visible_overlays(world).should eq(1)
    12.times { visible_overlays(world, 0.05_f32) }
    visible_overlays(world).should eq(0)
    book.chart_open = true
    visible_overlays(world).should eq(1)
    book.chart_open = false
    visible_overlays(world).should eq(0)
    storage.read?("saves/voyage.json").should eq(data)
  ensure
    world.try &.close
    dir.try { |path| FileUtils.rm_rf(path.to_s) }
  end
end
