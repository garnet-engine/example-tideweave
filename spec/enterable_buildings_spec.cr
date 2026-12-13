require "spec"
require "file_utils"
require "garnet-physics3d-scene"
require "../buildings"

private alias TW = Garnet::Examples::Tideweave
private alias B = Garnet::Building
private alias S = Garnet::Scene::Components
private alias M = Garnet::Math

private def wait_for_enterable(world : Garnet::World, host : Garnet::Entity, timeout : Time::Span = 15.seconds) : TW::Buildings::SpawnedEnterableTag
  deadline = Time.instant + timeout
  loop do
    world.frame(0.05_f32)
    if tag = host[TW::Buildings::SpawnedEnterableTag]?
      return tag
    end
    raise "Timed out waiting for enterable building to spawn" if Time.instant >= deadline
    sleep 5.milliseconds
  end
end

describe "Tideweave Enterable Modular Buildings" do
  {% if flag?(:execution_context) %}
    around_each do |example|
      err : Exception? = nil
      Fiber::ExecutionContext::Isolated.new("enterable-buildings-spec") do
        example.run
      rescue ex
        err = ex
      end.wait
      if failure = err
        raise failure
      end
    end
  {% end %}

  it "uses cooked maps on both graphics targets and leaves new art alone" do
    root = File.expand_path("..", __DIR__)
    shared = Dir.glob(Path[root, "assets/buildings/shared_textures/*.png"]).sort.first
    original = Garnet::Content::FileSource.new(shared)
    changed = Garnet::Content::MemorySource.new("replacement art".to_slice)
    %w[metal desktop].each do |target|
      packs = TW::Buildings::BuildingPacks.new(root, target)
      source = packs.resolve(original)
      source.should be_a(Garnet::Content::PakSource)
      cooked = source.open { |io| Garnet::Graphics::KTX2.read(io) }
      cooked.width.should be <= 768
      cooked.levels.size.should be > 1
      cooked.format.astc?.should eq(target == "metal")
      cooked.format.bc7?.should eq(target == "desktop")
      packs.resolve(changed).should be(changed)
    end
  end

  it "loads interior and street geometry from a player containing only building packs" do
    base = File.expand_path("../assets/buildings", __DIR__)
    player = File.tempname("tideweave-packs")
    folder = File.join(player, "assets/buildings")
    Dir.mkdir_p(folder)
    # Exercise a real package layout without requiring permission to
    # create directory symlinks on Windows.
    {% if flag?(:win32) %}
      FileUtils.cp_r(File.join(base, "stream"), File.join(folder, "stream"))
    {% else %}
      File.symlink(File.join(base, "stream"), File.join(folder, "stream"))
    {% end %}
    packs = TW::Buildings::BuildingPacks.new(player)
    cache = TW::Buildings::BlueprintCache.new(player)
    source = TW::Buildings::BlueprintCache.new
    {"interior_props/**/*.glb", "baloa_composed_v1/**/*.glb", "solis_composed_v1/**/*.glb"}.each do |pattern|
      file = Dir.glob(Path[base, pattern]).sort!.first
      relative = Path.new(file).relative_to(base).to_posix.to_s
      # Archive names contain forward slashes even on Windows. Both
      # blueprint lookups and native callers must resolve the same entry.
      expanded = File.expand_path(relative, folder)
      File.file?(expanded).should be_false
      model = packs.model?(expanded) || fail "Missing packed geometry for #{relative}"
      model.should be_a(Garnet::Content::PakSource)
      model.same?(packs.model?(File.join(folder, ".", relative))).should be_true
      tile = B::TileDefinition.new("piece", :prop, relative)
      packed = cache.fetch_tile(folder, tile)
      original = source.fetch_tile(base, tile)
      packed.full.should_not be_empty
      packed.full.map(&.mesh.positions.to_a).should eq(original.full.map(&.mesh.positions.to_a))
      packed.full.map(&.mesh.indices.to_a).should eq(original.full.map(&.mesh.indices.to_a))
    end
    cache.textures.should_not be_empty
    cache.textures.keys.all?(&.starts_with?("sha256:")).should be_true
  ensure
    FileUtils.rm_rf(player) if player
  end

  it "keeps distant rooms unloaded and releases their assets without replacing the house" do
    world = Garnet::World.new
    world.resource(Garnet::Scene::CollisionWorld3D) { Garnet::Scene::CollisionWorld3D.new }
    world.add_plugin(Garnet::Physics3D::Scene::Plugin.new)
    world.add_plugin(TW::Buildings::Plugin.new(async: false))
    koa = world.spawn(S::CharacterController3D.new, S::Transform3D.new(60, 0, 0))
    host = world.spawn(S::Transform3D.new, TW::Buildings::EnterableBuilding.new(
      blueprint: "assets/buildings/baloa_composed_v1/arch_kora_cottage/building_blueprint.json"))
    root = wait_for_enterable(world, host).building_entity
    cache = world.resource(TW::Buildings::BlueprintCache)
    house = root[B::Components::Building]
    house.furnished?.should be_false
    count = cache.tiles.size
    door = house.door?("F0_Front_0") || fail "expected the front door"
    koa << S::Transform3D.new(0, 0, 8)
    2.times { world.frame(0.05_f32) }
    root[B::Components::Building].furnished?.should be_true
    cache.tiles.size.should be > count
    koa << S::Transform3D.new(0, 0, 23)
    world.frame(0.05_f32)
    root[B::Components::Building].furnished?.should be_true
    koa << S::Transform3D.new(60, 0, 0)
    2.times { world.frame(0.05_f32) }
    root[B::Components::Building].furnished?.should be_false
    root[B::Components::Building].door?("F0_Front_0").should be(door)
    cache.tiles.size.should eq(count)
  ensure
    world.try &.close
  end

  it "parses all 16 Baloa Cove & Port Solis blueprints with valid palettes and shared interior props" do
    root = File.expand_path("..", __DIR__)
    blueprints = %w[
      assets/buildings/baloa_composed_v1/arch_kora_cottage/building_blueprint.json
      assets/buildings/baloa_composed_v1/arch_kora_cottage_coral/building_blueprint.json
      assets/buildings/baloa_composed_v1/arch_kora_cottage_shrine/building_blueprint.json
      assets/buildings/baloa_composed_v1/arch_kora_cottage_bluff/building_blueprint.json
      assets/buildings/baloa_composed_v1/arch_weaving_longhouse/building_blueprint.json
      assets/buildings/baloa_composed_v1/arch_open_boathouse/building_blueprint.json
      assets/buildings/baloa_composed_v1/arch_market_canopy/building_blueprint.json
      assets/buildings/baloa_composed_v1/arch_reef_watchtower/building_blueprint.json
      assets/buildings/baloa_composed_v1/arch_reef_lighthouse/building_blueprint.json
      assets/buildings/solis_composed_v1/arch_solis_villa/building_blueprint.json
      assets/buildings/solis_composed_v1/arch_med_townhouse/building_blueprint.json
      assets/buildings/solis_composed_v1/arch_med_townhouse_1s/building_blueprint.json
      assets/buildings/solis_composed_v1/arch_med_townhouse_plaza/building_blueprint.json
      assets/buildings/solis_composed_v1/arch_med_townhouse_3s/building_blueprint.json
      assets/buildings/solis_composed_v1/arch_med_townhouse_3s_tower/building_blueprint.json
      assets/buildings/solis_composed_v1/arch_med_townhouse_miller/building_blueprint.json
    ]

    prop_paths = Set(String).new
    blueprints.each do |rel|
      full = File.join(root, rel)
      File.file?(full).should be_true
      bp = B::Blueprint.from_json(File.read(full))
      bp.version.should eq(B::Blueprint::CONTRACT_VERSION)
      bp.floors.should_not be_empty
      bp.roof.should_not be_nil
      bp_dir = File.dirname(full)
      bp.palette.each_value do |defn|
        piece_abs = File.expand_path(defn.glb, bp_dir)
        File.file?(piece_abs).should be_true
        prop_paths << piece_abs if defn.role.prop?
        if stub = defn.stub_glb
          File.file?(File.expand_path(stub, bp_dir)).should be_true
        end
      end
    end

    # Confirm shared interior props resolve across the 16 buildings
    prop_paths.size.should be >= 60
  end

  it "gives the composed open boathouse a non-walkable boat slip cutout surrounded by walkable walkways" do
    root = File.expand_path("..", __DIR__)
    full = File.join(root, "assets/buildings/baloa_composed_v1/arch_open_boathouse/building_blueprint.json")
    bp = B::Blueprint.from_json(File.read(full))
    f0 = bp.floors.first
    walkable = f0.cells.count(&.walkable?)
    non_walkable = f0.cells.count { |cell| !cell.walkable? }
    walkable.should be > 0
    non_walkable.should be > 0
  end

  it "spawns an enterable Baloa cottage with deduplicated mipmapped textures, auto-opening door, cutaway, and walkable deck" do
    world = Garnet::World.new
    world.resource(Garnet::Scene::CollisionWorld3D) { Garnet::Scene::CollisionWorld3D.new }
    world.add_plugin(Garnet::Physics3D::Scene::Plugin.new)
    world.add_plugin(TW::Buildings::Plugin.new)

    world.spawn(
      S::Camera3D.perspective(0.8_f32),
      S::Transform3D.new(position: M::Vec3.new(10_f32, 10_f32, 14_f32)),
    )
    koa = world.spawn(
      S::CharacterController3D.new,
      S::Transform3D.new(position: M::Vec3.new(0_f32, 0_f32, 12_f32)),
    )
    host = world.spawn(
      S::Transform3D.new(position: M::Vec3.zero),
      TW::Buildings::EnterableBuilding.new(
        blueprint: "assets/buildings/baloa_composed_v1/arch_kora_cottage/building_blueprint.json",
        fade_speed: 60.0_f32,
      ),
    )

    tag = wait_for_enterable(world, host)
    world.frame(0.1_f32)

    koa[B::Components::CutawayTarget]?.should_not be_nil
    bcomp = tag.building_entity[B::Components::Building]? || fail("Expected Building component")
    roof_ent = bcomp.roof_entity || fail("Expected roof entity")
    door_ent = bcomp.door?("F0_Front_0") || fail("Expected front door F0_Front_0")

    # Outside: roof visible, door closed, shared textures mipmapped
    roof_ent[S::Visibility].visible?.should be_true
    door_ent[B::Components::BuildingDoor].open?.should be_false

    cache = world.resource(TW::Buildings::BlueprintCache)
    cache.textures.should_not be_empty
    cache.textures.each_value do |tex|
      tex.resource.mipmaps?.should be_true
    end
    cache.tiles.each_value do |tile_asset|
      tile_asset.full.each do |draw|
        draw.material.program.should eq(Garnet::Graphics::Materials3D::STYLIZED_LIT_PROGRAM) unless draw.material.unlit?
      end
    end

    # Walk up entry stairs onto porch near front door -> elevated deck height & door swings open
    collision = world.resource(Garnet::Scene::CollisionWorld3D)
    porch_y = collision.sample_ground_y(world, 0.0_f32, 3.2_f32, 2.0_f32)
    porch_y.should be_close(2.31_f32, 0.1_f32)

    koa << S::Transform3D.new(position: M::Vec3.new(0.0_f32, 2.31_f32, 3.2_f32))
    3.times { world.frame(0.1_f32) }
    door_ent[B::Components::BuildingDoor].open?.should be_true

    # Step through the open doorway (must not be blocked by wall collider!)
    collision.blocked?(world, 0.0_f32, 2.925_f32, 0.45_f32).should be_false
    # Solid side wall must still block
    collision.blocked?(world, -3.825_f32, 0.0_f32, 0.45_f32).should be_true

    # Step inside main room -> roof & camera-facing walls cut away cleanly
    koa << S::Transform3D.new(position: M::Vec3.new(0.0_f32, 2.31_f32, 0.0_f32))
    3.times { world.frame(0.1_f32) }
    tag.building_entity[B::Components::Building].active_floor.should eq(0)
    roof_ent[S::Visibility].visible?.should be_false

    # Step back outside -> roof restores & door closes
    koa << S::Transform3D.new(position: M::Vec3.new(0.0_f32, 0.0_f32, 12.0_f32))
    5.times { world.frame(0.2_f32) }
    tag.building_entity[B::Components::Building].active_floor.should be_nil
    roof_ent[S::Visibility].visible?.should be_true
    door_ent[B::Components::BuildingDoor].open?.should be_false
    world.close
  end

  it "supports multi-story Solis villa floor hiding and stair climbing" do
    world = Garnet::World.new
    world.resource(Garnet::Scene::CollisionWorld3D) { Garnet::Scene::CollisionWorld3D.new }
    world.add_plugin(Garnet::Physics3D::Scene::Plugin.new)
    world.add_plugin(TW::Buildings::Plugin.new)

    world.spawn(
      S::Camera3D.perspective(0.8_f32),
      S::Transform3D.new(position: M::Vec3.new(10_f32, 10_f32, 14_f32)),
    )
    koa = world.spawn(
      S::CharacterController3D.new,
      S::Transform3D.new(position: M::Vec3.new(0_f32, 0.1_f32, 0.0_f32)),
    )
    host = world.spawn(
      S::Transform3D.new(position: M::Vec3.zero),
      TW::Buildings::EnterableBuilding.new(
        blueprint: "assets/buildings/solis_composed_v1/arch_solis_villa/building_blueprint.json",
        fade_speed: 60.0_f32,
      ),
    )

    tag = wait_for_enterable(world, host)
    2.times { world.frame(0.1_f32) }
    bcomp = tag.building_entity[B::Components::Building]? || fail("Expected Building component")
    bcomp.floor_entities.size.should eq(2)
    bcomp.active_floor.should eq(0)
    bcomp.floor_entities[1][S::Visibility].visible?.should be_false
    (bcomp.roof_entity || fail("Missing roof"))[S::Visibility].visible?.should be_false

    # Move upstairs to Floor 1 -> Floor 1 becomes visible while roof stays hidden
    koa << S::Transform3D.new(position: M::Vec3.new(1.0_f32, 3.4_f32, 0.0_f32))
    3.times { world.frame(0.1_f32) }
    tag.building_entity[B::Components::Building].active_floor.should eq(1)
    bcomp.floor_entities[1][S::Visibility].visible?.should be_true
    (bcomp.roof_entity || fail("Missing roof"))[S::Visibility].visible?.should be_false
    world.close
  end

  it "smoothly zooms the follow camera in when entering a house and back out on exit" do
    world = Garnet::World.new
    world.resource(Garnet::Scene::CollisionWorld3D) { Garnet::Scene::CollisionWorld3D.new }
    world.add_plugin(Garnet::Physics3D::Scene::Plugin.new)
    world.add_plugin(Garnet::Scene::CameraFollow3DPlugin.new)
    world.add_plugin(TW::Buildings::Plugin.new)

    base_offset = M::Vec3.new(0.0_f32, 20.7_f32, 42.5_f32)
    base_pitch = -0.264_f32
    base_dof = S::DepthOfFieldConfig.new(51.8_f32, 28.0_f32, 5.5_f32, 4.2_f32)

    cam = world.spawn(
      S::Camera3D.perspective(0.5_f32),
      S::Transform3D.new(position: base_offset),
      S::CameraFollow3D.new(offset: base_offset, smoothing: 7.5_f32, pitch: base_pitch),
      S::PostProcess3D.new(depth_of_field: base_dof),
    )
    koa = world.spawn(
      S::CharacterController3D.new,
      S::Transform3D.new(position: M::Vec3.new(0_f32, 0_f32, 12_f32)),
    )
    host = world.spawn(
      S::Transform3D.new(position: M::Vec3.zero),
      TW::Buildings::EnterableBuilding.new(
        blueprint: "assets/buildings/baloa_composed_v1/arch_kora_cottage/building_blueprint.json",
        fade_speed: 60.0_f32,
      ),
    )

    # Wait for async preload & spawn while Koa is outside
    wait_for_enterable(world, host)
    # Outdoors: camera stays at its exact baseline offset, pitch, and DoF focus
    3.times { world.frame(0.05_f32) }
    cam[S::CameraFollow3D].offset.should eq(base_offset)
    cam[S::CameraFollow3D].pitch.should eq(base_pitch)
    cam[S::PostProcess3D].depth_of_field.should eq(base_dof)

    # Step inside -> first short frame transitions partway (smooth, not an instant snap)
    koa << S::Transform3D.new(position: M::Vec3.new(0.0_f32, 2.31_f32, 0.0_f32))
    world.frame(0.05_f32)
    mid_in = cam[S::CameraFollow3D].offset.z
    target_in_z = base_offset.z * TW::Buildings::Plugin::INDOOR_OFFSET_SCALE
    mid_in.should be < base_offset.z
    mid_in.should be > target_in_z

    # After settling indoors -> reaches zoomed-in offset, steeper pitch, and closer DoF focus
    30.times { world.frame(0.05_f32) }
    in_follow = cam[S::CameraFollow3D]
    in_follow.offset.x.should be_close(0.0_f32, 0.01_f32)
    in_follow.offset.y.should be_close(base_offset.y * TW::Buildings::Plugin::INDOOR_OFFSET_SCALE, 0.05_f32)
    in_follow.offset.z.should be_close(target_in_z, 0.05_f32)
    (in_follow.pitch || fail("Expected pitch")).should be_close(
      base_pitch + TW::Buildings::Plugin::INDOOR_PITCH_DELTA, 0.002_f32
    )
    in_dof = cam[S::PostProcess3D].depth_of_field || fail("Expected DoF")
    in_dof.focus_distance.should be < 30.0_f32
    in_dof.focus_distance.should be > 18.0_f32

    # Step back outside -> transitions partway first, then settles cleanly to outdoor baseline
    koa << S::Transform3D.new(position: M::Vec3.new(0.0_f32, 0.0_f32, 12.0_f32))
    world.frame(0.05_f32)
    mid_out = cam[S::CameraFollow3D].offset.z
    mid_out.should be > target_in_z
    mid_out.should be < base_offset.z

    35.times { world.frame(0.05_f32) }
    cam[S::CameraFollow3D].offset.should eq(base_offset)
    cam[S::CameraFollow3D].pitch.should eq(base_pitch)
    cam[S::PostProcess3D].depth_of_field.should eq(base_dof)
    world.close
  end

  it "auto-tiles Baloa Cove's contiguous dock networks with walkable decks and sloped beach stairs" do
    root_dir = File.expand_path("..", __DIR__)
    dock_docs = %w[
      assets/buildings/baloa_composed_v1/docks/baloa_west_dock.dock.json
      assets/buildings/baloa_composed_v1/docks/baloa_east_dock.dock.json
    ]

    dock_docs.each do |rel|
      full = File.join(root_dir, rel)
      File.file?(full).should be_true
      doc = B::DockDocument.from_json(File.read(full))
      bp = B::DockSolver.to_blueprint(doc)
      bp_dir = File.dirname(full)
      bp.palette.each_value do |defn|
        File.file?(File.expand_path(defn.glb, bp_dir)).should be_true
      end
      surfaces = B::DockSolver.walk_surfaces(doc)
      surfaces.any? { |surf| !surf.stairs? }.should be_true
      surfaces.any?(&.stairs?).should be_true
    end

    world = Garnet::World.new
    world.resource(Garnet::Scene::CollisionWorld3D) { Garnet::Scene::CollisionWorld3D.new }
    world.add_plugin(Garnet::Physics3D::Scene::Plugin.new)
    world.add_plugin(TW::Buildings::Plugin.new(async: false))

    dock_host = world.spawn(
      S::Transform3D.new(position: M::Vec3.new(-76.0_f32, 1.18_f32, 8.0_f32)),
      TW::Buildings::TiledDock.new(
        document: "assets/buildings/baloa_composed_v1/docks/baloa_west_dock.dock.json",
      ),
    )
    world.frame(0.05_f32)

    dock_host[TW::Buildings::SpawnedDockTag]?.should_not be_nil
    collision = world.resource(Garnet::Scene::CollisionWorld3D)

    # Center of West Work Plaza (col 3, row 1 -> world x=-62, z=14) stands cleanly at deck y=1.18
    deck_y = collision.sample_ground_y(world, -62.0_f32, 14.0_f32, 1.0_f32)
    deck_y.should be_close(1.18_f32, 0.05_f32)

    # Beach stairs (col 17, row 0 -> world x=-6, z=8..12) descend smoothly toward beach (z=8.5 < 1.18)
    stair_top = collision.sample_ground_y(world, -6.0_f32, 11.5_f32, 1.0_f32)
    stair_bot = collision.sample_ground_y(world, -6.0_f32, 8.5_f32, 0.5_f32)
    stair_top.should be > stair_bot
    stair_bot.should be < 0.6_f32
    world.close
  end

  it "connects West Harbor Dock flush into Open Boathouse and drops through the central water-slip cutout" do
    world = Garnet::World.new
    world.resource(Garnet::Scene::CollisionWorld3D) { Garnet::Scene::CollisionWorld3D.new }
    world.add_plugin(Garnet::Physics3D::Scene::Plugin.new)
    world.add_plugin(TW::Buildings::Plugin.new(async: false))

    world.spawn(
      S::Camera3D.perspective(0.8_f32),
      S::Transform3D.new(position: M::Vec3.new(-72.0_f32, 12.0_f32, 28.0_f32)),
    )
    koa = world.spawn(
      S::CharacterController3D.new,
      S::Transform3D.new(position: M::Vec3.new(-74.0_f32, 1.18_f32, 14.0_f32)),
    )
    # Lagoon seabed beneath the dock and boathouse (y = -1.80, matching Baloa Cove harbor floor)
    world.spawn(
      S::Transform3D.new(position: M::Vec3.new(-80.0_f32, 0.0_f32, 14.0_f32)),
      S::WalkSurface3D.new(width: 40.0_f32, depth: 40.0_f32, surface_y: -1.80_f32, step_height: 1.4_f32),
    )
    world.spawn(
      S::Transform3D.new(position: M::Vec3.new(-76.0_f32, 1.18_f32, 8.0_f32)),
      TW::Buildings::TiledDock.new(
        document: "assets/buildings/baloa_composed_v1/docks/baloa_west_dock.dock.json",
      ),
    )
    boathouse = world.spawn(
      S::Transform3D.new(position: M::Vec3.new(-80.8_f32, -1.70_f32, 14.0_f32)),
      TW::Buildings::EnterableBuilding.new(
        blueprint: "assets/buildings/baloa_composed_v1/arch_open_boathouse/building_blueprint.json",
        fade_speed: 60.0_f32,
      ),
    )

    tag = wait_for_enterable(world, boathouse)
    world.frame(0.1_f32)
    collision = world.resource(Garnet::Scene::CollisionWorld3D)

    # Seamless flush crossing from West Harbor Dock across x=-76 into the boathouse east walkway
    {-74.0_f32, -76.0_f32, -77.5_f32}.each do |world_x|
      collision.blocked?(world, world_x, 14.0_f32, 0.42_f32, above: 1.4_f32).should be_false
      collision.sample_ground_y(world, world_x, 14.0_f32, 1.18_f32).should be_close(1.18_f32, 0.05_f32)
    end

    # U-shaped boathouse walkways (west & north) are walkable at flush deck height ~1.18
    collision.sample_ground_y(world, -84.2_f32, 14.0_f32, 1.18_f32).should be_close(1.18_f32, 0.05_f32)
    collision.sample_ground_y(world, -80.8_f32, 10.6_f32, 1.18_f32).should be_close(1.18_f32, 0.05_f32)

    # Central water-slip opening (local x in (-2.4, 2.4), z in (-2.4, 4.8)) has NO walk surface -> drops to water!
    slip_y = collision.sample_ground_y(world, -80.8_f32, 14.5_f32, 1.18_f32)
    slip_y.should be < 0.0_f32

    # Front boat-slip opening (+Z) is unblocked; solid back, west, and back-right half-wall still block
    collision.blocked?(world, -80.8_f32, 18.8_f32, 0.42_f32, above: 1.4_f32).should be_false
    collision.blocked?(world, -80.8_f32, 9.2_f32, 0.42_f32, above: 1.4_f32).should be_true
    collision.blocked?(world, -85.6_f32, 14.0_f32, 0.42_f32, above: 1.4_f32).should be_true
    collision.blocked?(world, -76.0_f32, 10.4_f32, 0.42_f32, above: 1.4_f32).should be_true

    # Stepping onto the boathouse walkway activates roof cutaway
    koa << S::Transform3D.new(position: M::Vec3.new(-77.5_f32, 1.18_f32, 14.0_f32))
    3.times { world.frame(0.1_f32) }
    bcomp = tag.building_entity[B::Components::Building]? || fail("Expected Building component")
    bcomp.active_floor.should eq(0)
    (bcomp.roof_entity || fail("Expected roof"))[S::Visibility].visible?.should be_false
    world.close
  end
end
