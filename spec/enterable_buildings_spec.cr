require "spec"
require "garnet-physics3d-scene"
require "../buildings"

private alias TW = Garnet::Examples::Tideweave
private alias B = Garnet::Building
private alias S = Garnet::Scene::Components
private alias M = Garnet::Math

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

  it "parses all 12 Baloa Cove & Port Solis blueprints with valid palettes and shared interior props" do
    root = File.expand_path("..", __DIR__)
    blueprints = %w[
      assets/buildings/baloa_composed_v1/arch_kora_cottage/building_blueprint.json
      assets/buildings/baloa_composed_v1/arch_kora_cottage_coral/building_blueprint.json
      assets/buildings/baloa_composed_v1/arch_kora_cottage_shrine/building_blueprint.json
      assets/buildings/baloa_composed_v1/arch_kora_cottage_bluff/building_blueprint.json
      assets/buildings/baloa_composed_v1/arch_weaving_longhouse/building_blueprint.json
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

    # Confirm shared interior props resolve across the 12 buildings
    prop_paths.size.should be >= 60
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

    2.times { world.frame(0.1_f32) }

    koa[B::Components::CutawayTarget]?.should_not be_nil
    tag = host[TW::Buildings::SpawnedEnterableTag]? || fail("Expected SpawnedEnterableTag")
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

    3.times { world.frame(0.1_f32) }
    tag = host[TW::Buildings::SpawnedEnterableTag]? || fail("Expected SpawnedEnterableTag")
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
end
