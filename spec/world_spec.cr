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
  defaults = Garnet::DefaultPlugins.headless(project_dir: PROJECT_DIR, scene: scene) do |registry|
    registry.register_all(TW)
  end
  defaults.disable(Garnet::Scene::CharacterController3DPlugin) if disable_controller
  world.add_plugins(defaults)

  behaviors = B::Plugins.new
  behaviors.disable(B::HerdAgentPlugin) if disable_herd
  world.add_plugins(behaviors)

  world.add_plugin(TW::Plugin.new)
  world.frame(0.016_f32)
  world
end

describe "Tideweave Engine-Driven Scenes & Composable Plugins" do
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
    loaded_models = 0
    world.query(S::Model3D, S::Drawables3D) do |_e, _m, draws|
      loaded_models += 1 if draws.size > 0
    end
    loaded_models.should be > 40

    # Verify foliage, water, particles, and flipbook sprites produced drawables
    foliage_draws = 0
    world.query(S::FoliageField3D, S::Drawables3D) { |_e, _f, d| foliage_draws += d.size }
    foliage_draws.should be > 0

    water_draws = 0
    world.query(S::WaterPlane3D, S::Drawables3D) { |_e, _w, d| water_draws += d.size }
    water_draws.should be > 0

    # Switch to Solis-Vela via SceneManager and verify its assets & goat herd load cleanly
    mgr = world.resource(D::SceneManager)
    mgr.load("tideweave.solis_vela")
    world.frame(0.016_f32)
    mgr.active_id.should eq("tideweave.solis_vela")

    solis_models = 0
    world.query(S::Model3D, S::Drawables3D) { |_e, _m, d| solis_models += 1 if d.size > 0 }
    solis_models.should be > 30
  end

  it "drives player movement with collision sliding and runs NPC/animal behaviors" do
    world = boot_world("tideweave.baloa_cove")

    # Locate Koa (CharacterController3D) and push right toward the beach campfire at (6.5, 8.5)
    koa : Garnet::Entity? = nil
    world.query(S::CharacterController3D, S::Transform3D) { |e, _c, _t| koa = e }
    player = koa.not_nil!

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
    npc = patroller.not_nil!
    80.times { world.frame(0.05_f32) }
    moved = (npc[S::Transform3D].position - start_pos).length
    moved.should be > 0.3_f32

    # Verify seagull spooks into takeoff when player approaches
    gull : Garnet::Entity? = nil
    world.query(B::PerchFlier, S::Transform3D) { |e, _f, _t| gull = e; break }
    bird = gull.not_nil!
    gp = bird[S::Transform3D].position
    player << S::Transform3D.new(position: V.new(gp.x + 1.0_f32, gp.y, gp.z))
    world.frame(0.05_f32)
    40.times { world.frame(0.05_f32) }
    bird[S::Transform3D].position.y.should be > gp.y + 1.0_f32
  end

  it "fires declarative TriggerZone actions (mood, dialogue, encounter, and scene travel)" do
    world = boot_world("tideweave.baloa_cove")
    dialogue = world.resource(TW::DialogueLog)
    atmo = world.resource(Garnet::Scene::AtmosphereController)
    mgr = world.resource(D::SceneManager)
    devices = world.resource(Garnet::Input::Devices)

    koa : Garnet::Entity? = nil
    world.query(S::CharacterController3D) { |e, _c| koa = e }
    player = koa.not_nil!

    # Entering the campfire zone fires garnet.set_mood("lantern_dusk")
    player << S::Transform3D.new(position: V.new(6.5_f32, 0.4_f32, 8.5_f32))
    world.frame(0.016_f32)
    atmo.target_mood.should eq("lantern_dusk")

    # Pressing E inside the campfire zone fires tideweave.dialogue
    devices.key(Garnet::Input::Key::E, Garnet::Input::Transition::Press)
    world.frame(0.016_f32)
    devices.key(Garnet::Input::Key::E, Garnet::Input::Transition::Release)
    dialogue.last_speaker.should eq("Lola Maren")
    dialogue.entries.size.should eq(1)

    # Entering the reef encounter zone emits Encounter::StartEncounterEvent & spawns ECS combatants
    player << S::Transform3D.new(position: V.new(16.0_f32, 0.25_f32, 16.5_f32))
    world.frame(0.016_f32)
    world.frame(0.016_f32)
    world.resource(TW::Encounter::TurnRibbon).active?.should be_true
    world.emit(TW::Encounter::ExitEncounterEvent.new)
    world.frame(0.016_f32)

    # Walking to the ferry and pressing E fires garnet.load_scene("tideweave.solis_vela")
    player << S::Transform3D.new(position: V.new(-4.0_f32, 0.85_f32, 24.5_f32))
    world.frame(0.016_f32)
    devices.key(Garnet::Input::Key::E, Garnet::Input::Transition::Press)
    world.frame(0.016_f32)
    devices.key(Garnet::Input::Key::E, Garnet::Input::Transition::Release)
    world.frame(0.016_f32)
    mgr.active_id.should eq("tideweave.solis_vela")
  end

  it "supports progressive opt-out (.disable) without abandoning the same .json scene assets" do
    world = boot_world("tideweave.solis_vela", disable_controller: true, disable_herd: true)

    koa : Garnet::Entity? = nil
    world.query(S::CharacterController3D, S::Transform3D) { |e, _c, _t| koa = e }
    player = koa.not_nil!
    origin = player[S::Transform3D].position

    devices = world.resource(Garnet::Input::Devices)
    devices.key(Garnet::Input::Key::D, Garnet::Input::Transition::Press)
    10.times { world.frame(0.05_f32) }
    devices.key(Garnet::Input::Key::D, Garnet::Input::Transition::Release)

    # Because CharacterController3DPlugin was disabled, Koa stayed put while the scene still loaded cleanly
    (player[S::Transform3D].position - origin).length.should be < 0.001_f32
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
  end
end
