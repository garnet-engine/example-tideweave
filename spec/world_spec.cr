require "spec"
require "garnet-graphics-stb"
require "garnet-model-gltf"
require "garnet-behaviors"
require "garnet-engine/default_plugins"
require "../handlers"

private alias TW = Garnet::Examples::Tideweave
private alias D = Garnet::SceneData
private alias S = Garnet::Scene::Components
private alias B = Garnet::Behaviors
private alias V = Garnet::Math::Vec3

PROJECT_DIR = File.expand_path("..", __DIR__)

private def boot_world(scene : String? = nil, *,
                       disable_controller : Bool = false,
                       disable_herd : Bool = false) : Garnet::World
  world = Garnet::World.new
  # These tests switch whole districts in a handful of frames. Own the
  # decode queue so closing one fixture finishes its jobs before the next.
  world.add_plugin(Garnet::JobsPlugin.new(workers: 4))
  defaults = Garnet::DefaultPlugins.headless(project_dir: PROJECT_DIR, scene: scene) do |registry|
    registry.register_all(TW)
  end
  defaults.disable(Garnet::Scene::CharacterController3DPlugin) if disable_controller
  world.add_resource(TW::GameFiles.catalog)
  world.add_plugins(defaults)

  behaviors = B::Plugins.new
  behaviors.disable(B::HerdAgentPlugin) if disable_herd
  world.add_plugins(behaviors)

  world.add_plugin(TW::Plugin.new)
  world.frame(0.016_f32)
  world
end

# Runs a physics step and the update after it: trigger zones are physics
# sensors, so a teleported actor's overlaps land on the next fixed step.
private def settle(world : Garnet::World) : Nil
  3.times { world.frame(1_f32 / 60) }
end

# Model decoding runs on the job pool. Count only attached drawables and
# let prepare_render adopt completed jobs before checking the full street.
private def loaded_models(world, minimum)
  deadline = Time.instant + 10.seconds
  loop do
    count = 0
    world.query(S::Model3D, S::Drawables3D) { |_, _, draws| count += 1 if draws.size > 0 }
    return count if count >= minimum || Time.instant >= deadline
    sleep 5.milliseconds
    world.frame(1_f32 / 60)
  end
end

describe "Tideweave Engine-Driven Scenes & Composable Plugins" do
  {% if flag?(:execution_context) %}
    around_each do |example|
      err : Exception? = nil
      Fiber::ExecutionContext::Isolated.new("world-spec") do
        example.run
      rescue ex
        err = ex
      end.wait
      if failure = err
        raise failure
      end
    end
  {% end %}

  it "loads Baloa Cove and Solis-Vela through DefaultPlugins with models, terrain, colliders, water, foliage, and behaviors" do
    world = boot_world("tideweave.baloa_cove")

    # Verify TerrainSampler, physics colliders, WalkSurface3D, and AtmosphereController populated from scene data
    terrain = world.resource(Garnet::Scene::TerrainSampler)
    terrain.sample_height(world, 0_f32, 0_f32).should_not be_nil

    collider_count = 0
    world.query(Garnet::Physics3D::Scene::Collider) { |_, _| collider_count += 1 }
    collider_count.should be > 40

    walk_count = 0
    world.query(S::WalkSurface3D) { |_, _| walk_count += 1 }
    walk_count.should be >= 2

    # Verify exported .glb models loaded into Drawables3D automatically via Model3DLoaderPlugin
    loaded_models(world, 41).should be > 40

    # Verify foliage, water, particles, and flipbook sprites produced drawables
    # (Foliage3DPlugin scatters asynchronously on worker jobs; allow it to attach).
    deadline = Time.instant + 5.seconds
    foliage_draws = 0
    loop do
      foliage_draws = 0
      world.query(S::FoliageField3D, S::Drawables3D) { |_e, _f, d| foliage_draws += d.size }
      break if foliage_draws > 0 || Time.instant > deadline
      sleep 5.milliseconds
      world.frame(0.016_f32)
    end
    foliage_draws.should be > 0

    water_draws = 0
    world.query(S::WaterPlane3D, S::Drawables3D) { |_e, _w, d| water_draws += d.size }
    water_draws.should be > 0

    # Switch to Solis-Vela via SceneManager and verify its assets & goat herd load cleanly
    mgr = world.resource(D::SceneManager)
    mgr.load("tideweave.solis_vela")
    world.frame(0.016_f32)
    mgr.active_id.should eq("tideweave.solis_vela")

    loaded_models(world, 31).should be > 30
  ensure
    world.try &.close
  end

  it "drives player movement with collision sliding and runs NPC/animal behaviors" do
    world = boot_world("tideweave.baloa_cove")

    # Locate Koa (CharacterController3D) and push right toward the beach campfire at (6.5, 8.5)
    koa : Garnet::Entity? = nil
    world.query(S::CharacterController3D, S::Transform3D) { |e, _c, _t| koa = e }
    player = koa || fail "missing Koa"

    player << S::Transform3D.new(position: V.new(3.0_f32, 0.4_f32, 8.5_f32))
    devices = world.resource(Garnet::Input::Devices)
    devices.key(Garnet::Input::Key::D, Garnet::Input::Transition::Press)
    25.times { world.frame(0.05_f32) }
    devices.key(Garnet::Input::Key::D, Garnet::Input::Transition::Release)

    p = player[S::Transform3D].position
    dist_fire = ::Math.hypot(p.x - 6.5_f32, p.z - 8.5_f32)
    dist_fire.should be >= 1.4_f32

    # Verify NPC waypoint patrol advances autonomously
    patroller : Garnet::Entity? = nil
    start_pos = V.new
    world.query(B::WaypointPatrol, S::Transform3D) do |e, _patrol, t|
      patroller = e
      start_pos = t.position
      break
    end
    npc = patroller || fail "missing patroller"
    80.times { world.frame(0.05_f32) }
    moved = (npc[S::Transform3D].position - start_pos).length
    moved.should be > 0.3_f32

    # Verify seagull spooks into takeoff when player approaches
    gull : Garnet::Entity? = nil
    world.query(B::PerchFlier, S::Transform3D) { |e, _f, _t| gull = e; break }
    bird = gull || fail "missing gull"
    gp = bird[S::Transform3D].position
    player << S::Transform3D.new(position: V.new(gp.x + 1.0_f32, gp.y, gp.z))
    world.frame(0.05_f32)
    40.times { world.frame(0.05_f32) }
    bird[S::Transform3D].position.y.should be > gp.y + 1.0_f32
  ensure
    world.try &.close
  end

  it "fires declarative TriggerZone actions (mood, dialogue, encounter, and scene travel)" do
    world = boot_world("tideweave.baloa_cove")
    dialogue = world.resource(TW::DialogueLog)
    atmo = world.resource(Garnet::Scene::AtmosphereController)
    mgr = world.resource(D::SceneManager)
    devices = world.resource(Garnet::Input::Devices)

    koa : Garnet::Entity? = nil
    world.query(S::CharacterController3D) { |e, _c| koa = e }
    player = koa || fail "missing Koa"

    # Entering the campfire zone fires garnet.set_mood("lantern_dusk")
    player << S::Transform3D.new(position: V.new(6.5_f32, 0.4_f32, 8.5_f32))
    settle(world)
    atmo.target_mood.should eq("lantern_dusk")

    # Pressing E inside the campfire zone fires tideweave.dialogue
    devices.key(Garnet::Input::Key::E, Garnet::Input::Transition::Press)
    world.frame(0.016_f32)
    devices.key(Garnet::Input::Key::E, Garnet::Input::Transition::Release)
    dialogue.last_speaker.should eq("Lola Maren")
    dialogue.entries.size.should eq(1)

    # Entering the reef encounter zone emits Encounter::StartEncounterEvent & spawns ECS combatants
    player << S::Transform3D.new(position: V.new(16.0_f32, 0.25_f32, 16.5_f32))
    settle(world)
    world.resource(TW::Encounter::TurnRibbon).active?.should be_true
    world.emit(TW::Encounter::ExitEncounterEvent.new)
    world.frame(0.016_f32)

    # The ferry stands over deep water. A teleport before the deck has
    # mounted starts a jump from the reef and carries Koa out of the zone.
    dock = (mgr.active || fail "missing cove").instance["dock_west_harbor"]
    deadline = Time.instant + 30.seconds
    until dock.has_component?(TW::Buildings::SpawnedDockTag)
      fail "ferry pier did not mount" if Time.instant > deadline
      world.frame(1_f32 / 60)
      sleep 3.milliseconds
    end

    # Walking to the ferry and pressing E fires garnet.load_scene("tideweave.solis_vela")
    player << S::Transform3D.new(position: V.new(-4.0_f32, 0.85_f32, 24.5_f32))
    settle(world)
    devices.key(Garnet::Input::Key::E, Garnet::Input::Transition::Press)
    world.frame(0.016_f32)
    devices.key(Garnet::Input::Key::E, Garnet::Input::Transition::Release)
    world.frame(0.016_f32)
    mgr.active_id.should eq("tideweave.solis_vela")
  ensure
    world.try &.close
  end

  it "blocks as the column collision did once movement is height aware" do
    # Samples a 0.5 m grid around each district's colliders with Koa's
    # radius: the column test (every collider blocks, however low or high)
    # against the height-aware one (only colliders rising more than the step
    # clearance above the ground there). Baloa Cove's differences are the
    # boardwalk passing over crag_10, a rock buried in the beach below it,
    # which the column wrongly blocked.
    {"tideweave.baloa_cove" => 60, "tideweave.solis_vela" => 5}.each do |scene, allowed|
      world = boot_world(scene)
      collision = world.resource(Garnet::Scene::CollisionWorld3D)
      clearance = collision.step_clearance || raise "Tideweave sets no step clearance"
      clearance.should eq(TW::Plugin::STEP_CLEARANCE)
      min_x = min_z = Float32::MAX
      max_x = max_z = -Float32::MAX
      world.plugin(Garnet::Physics3D::Scene::Plugin).each_collider do |_, collider, matrix|
        next if collider.sensor?
        at = matrix.translation
        min_x, max_x = {min_x, at.x}.min, {max_x, at.x}.max
        min_z, max_z = {min_z, at.z}.min, {max_z, at.z}.max
      end
      samples = 0
      differ = 0
      x = (min_x - 12).floor
      while x <= max_x + 12
        z = (min_z - 12).floor
        while z <= max_z + 12
          ground = collision.sample_ground_y(world, x, z)
          column = collision.blocked?(world, x, z, 0.45_f32)
          differ += 1 if column != collision.blocked?(world, x, z, 0.45_f32, above: ground + clearance)
          samples += 1
          z += 0.5_f32
        end
        x += 0.5_f32
      end
      samples.should be > 90_000
      differ.should be <= allowed
    ensure
      world.try &.close
    end
  end

  it "supports progressive opt-out (.disable) without abandoning the same .json scene assets" do
    world = boot_world("tideweave.solis_vela", disable_controller: true, disable_herd: true)

    koa : Garnet::Entity? = nil
    world.query(S::CharacterController3D, S::Transform3D) { |e, _c, _t| koa = e }
    player = koa || fail "missing Koa"
    origin = player[S::Transform3D].position

    devices = world.resource(Garnet::Input::Devices)
    devices.key(Garnet::Input::Key::D, Garnet::Input::Transition::Press)
    10.times { world.frame(0.05_f32) }
    devices.key(Garnet::Input::Key::D, Garnet::Input::Transition::Release)

    # Because CharacterController3DPlugin was disabled, Koa stayed put while the scene still loaded cleanly
    (player[S::Transform3D].position - origin).length.should be < 0.001_f32
  ensure
    world.try &.close
  end

  it "streams the other district in the background and switches to it without rebuilding" do
    world = boot_world("tideweave.baloa_cove")
    manager = world.resource(Garnet::SceneData::SceneManager)
    manager.preloaded?("tideweave.solis_vela").should be_true
    load = manager.load_async(TW::Plugin.other_district(manager.active_id || ""), additive: false)
    deadline = Time.instant + 30.seconds
    until load.done?
      raise "Solis-Vela did not stream in" if Time.instant > deadline
      world.frame(0.016_f32)
    end
    load.state.loaded?.should be_true
    manager.active_id.should eq("tideweave.solis_vela")
    manager.scenes.map(&.id).should eq(["tideweave.solis_vela"])
    manager.preloaded?("tideweave.baloa_cove").should be_true
  ensure
    world.try &.close
  end

  it "mounts theme-matched character-scale 3D battle scenes for Baloa Cove and Solis-Vela and restores the overworld on exit" do
    world = boot_world("tideweave.baloa_cove")
    mgr = world.resource(D::SceneManager)
    baloa = mgr.active || fail "missing Baloa"
    baloa_root = baloa.instance.root
    baloa_cam = baloa.instance["camera"]

    # Starting an encounter in Baloa Cove mounts battle_baloa_cove and suspends the overworld camera/root
    world.emit(TW::Encounter::StartEncounterEvent.new("coral_reef_snapper"))
    2.times { world.frame(0.016_f32) }
    mgr.scene?("tideweave.battle_baloa_cove").should_not be_nil
    baloa_root[S::Visibility]?.try(&.visible?).should be_false
    baloa_cam[S::ScreenCamera3D].active?.should be_false

    # Exiting cleanly unloads battle_baloa_cove and restores Baloa Cove intact
    world.emit(TW::Encounter::ExitEncounterEvent.new)
    2.times { world.frame(0.016_f32) }
    mgr.scene?("tideweave.battle_baloa_cove").should be_nil
    baloa_root[S::Visibility]?.try(&.visible?).should be_true
    baloa_cam[S::ScreenCamera3D].active?.should be_true

    # Switching to Solis-Vela and starting an encounter mounts battle_solis_vela
    mgr.load("tideweave.solis_vela")
    world.frame(0.016_f32)
    world.emit(TW::Encounter::StartEncounterEvent.new("coral_reef_snapper"))
    2.times { world.frame(0.016_f32) }
    mgr.scene?("tideweave.battle_solis_vela").should_not be_nil

    world.emit(TW::Encounter::ExitEncounterEvent.new)
    2.times { world.frame(0.016_f32) }
    mgr.scene?("tideweave.battle_solis_vela").should be_nil
  ensure
    world.try &.close
  end

  it "runs authored .animgraph.json and .anim.json assets live on paraw_west_2 via AnimatorPlugin" do
    world = boot_world("tideweave.baloa_cove")
    anim_lib = world.resource(D::AnimationLibrary)
    anim_lib.graph?("animgraph.paraw_sail").should_not be_nil
    anim_lib.clip?("anim.paraw_bob").should_not be_nil
    %w[swim climb jump].each do |name|
      clip = anim_lib.clip?("anim.koa_#{name}") || fail "Missing #{name} clip"
      pose = clip.sprite_pose(clip.duration, "left", wrap: false) || fail "Missing sprite pose"
      pose.row.should eq(1)
      pose.frame.column.should eq(7)
      pose.texture.should eq("char_koa_#{name}.png")
    end

    anim_lib.clip?("anim.paraw_surge").should_not be_nil
    scene = world.resource(D::SceneManager).active || fail "Missing Baloa Cove"
    target = scene.instance["paraw_west_2"]
    anim = target[D::Animator]
    anim.active_state("base").should eq("calm_bob")

    start_pos = target[S::Transform3D].position
    start_rot = target[S::Transform3D].rotation
    # Advance 2.2s so paraw_bob moves smoothly from trough (-0.215) to crest (-0.18)
    44.times { world.frame(0.05_f32) }
    crest_pos = target[S::Transform3D].position
    crest_rot = target[S::Transform3D].rotation

    # Boat remains moored in X/Z while gently heaving (~3.5cm) and rolling (~1.7 deg)
    crest_pos.x.should be_close(start_pos.x, 0.01_f32)
    crest_pos.z.should be_close(start_pos.z, 0.01_f32)
    (crest_pos.y - start_pos.y).abs.should be > 0.015_f32
    rot_delta = (crest_rot.x - start_rot.x).abs + (crest_rot.y - start_rot.y).abs + (crest_rot.z - start_rot.z).abs
    rot_delta.should be > 0.005_f32

    # Drive the graph's wind_gust parameter live to transition into wind_surge and back
    anim.set_bool("wind_gust", true)
    10.times { world.frame(0.05_f32) }
    anim.active_state("base").should eq("wind_surge")

    anim.set_bool("wind_gust", false)
    12.times { world.frame(0.05_f32) }
    anim.active_state("base").should eq("calm_bob")
  ensure
    world.try &.close
  end
end
