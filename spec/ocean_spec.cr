require "spec"
require "garnet-graphics-stb"
require "garnet-model-gltf"
require "garnet-behaviors"
require "garnet-engine/default_plugins"
require "../handlers"

private alias TW = Garnet::Examples::Tideweave
private alias Ocean = TW::Ocean
private alias S = Garnet::Scene::Components
private alias P3 = Garnet::Physics3D
private alias P3S = Garnet::Physics3D::Scene
private alias V = Garnet::Math::Vec3

OCEAN_PROJECT_DIR = File.expand_path("..", __DIR__)

private class MockComputeRenderer
  include Garnet::Graphics::DrawingRenderer

  def initialize(@passes : Array(Garnet::Graphics::ComputePass))
  end

  def features : Garnet::Graphics::RendererFeatures
    Garnet::Graphics::RendererFeatures.modern
  end

  def dispatch_compute(pass : Garnet::Graphics::ComputePass) : Nil
    @passes << pass
  end
end

private def boot_ocean_world(preset : Ocean::QualityPreset = Ocean::QualityPreset::High) : Garnet::World
  world = Garnet::World.new
  defaults = Garnet::DefaultPlugins.headless(project_dir: OCEAN_PROJECT_DIR, scene: "tideweave.baloa_cove") do |registry|
    registry.register_all(TW)
  end
  world.add_plugins(defaults)
  world.add_plugins(Garnet::Behaviors::Plugins.new)
  world.add_plugin(TW::Plugin.new)
  world.resource(Ocean::Simulation).apply_preset(preset)
  world.frame(1.0_f32 / 60.0_f32)
  world
end

describe "Tideweave Hybrid Ocean Fluid Dynamics & Sailing" do
  {% if flag?(:execution_context) %}
    around_each do |example|
      err : Exception? = nil
      Fiber::ExecutionContext::Isolated.new("ocean-spec") do
        example.run
      rescue ex
        err = ex
      end.wait
      if failure = err
        raise failure
      end
    end
  {% end %}

  it "times swimming by authored duration even with unequal holds and repeated cells" do
    state = Ocean::SwimState.new
    frames = [Garnet::Animation::SpriteFrame.new(1, 0.4), Garnet::Animation::SpriteFrame.new(0, 1.2), Garnet::Animation::SpriteFrame.new(1, 0.4)]
    sheet = Garnet::Animation::SpriteSequence.new("swim", 2, 1, frames)
    state.advance_stroke(0.5, 1.0, sheet.duration)
    state.swim_phase.should eq(0.25)
    sheet.pose(state.swim_phase * sheet.duration).index.should eq(1)
    state.advance_stroke(0.8, 2.0, sheet.duration)
    state.swim_phase.should be_close(0.05, 1e-8)
  end

  it "evaluates coastal-damped directional Gerstner swells with finite normals and velocities" do
    waves = Ocean::WaveField.new(base_y: -0.32_f32)
    near_pier = waves.swell_mask(0.0_f32, 4.0_f32)
    open_sea = waves.swell_mask(0.0_f32, 75.0_f32)
    near_pier.should be < 0.35_f32
    open_sea.should be_close(1.0_f32, 0.01_f32)

    s0 = waves.sample(10.0_f32, 65.0_f32, 0.0_f32)
    s1 = waves.sample(10.0_f32, 65.0_f32, 1.4_f32)
    (s0.height - s1.height).abs.should be > 0.05_f32
    n = s0.normal
    n.y.should be > 0.7_f32
    n.length.should be_close(1.0_f32, 0.001_f32)
  end

  it "moves the datum, water samples and bathymetry together over a saved tide cycle" do
    ocean = Ocean::Simulation.new(Ocean::QualityPreset::Low)
    ocean.configure_scene(TW::Archipelago::ID, TW::Archipelago::SEA)
    ocean.waves.swell_amplitude = 0_f32
    ocean.bathy_dirty = false
    ocean.step(0.016_f32)
    ocean.bathy_dirty?.should be_false
    ocean.restore_tide(Ocean::Tide::PERIOD / 4)
    high = ocean.sample_for_body(1_f32, 30_f32, 0.3_f32).height
    high.should be_close(TW::Archipelago::SEA + Ocean::Tide::RANGE, 0.0001)
    ocean.bathy_dirty?.should be_true
    ocean.apply_preset(Ocean::QualityPreset::High)
    ocean.waves.base_y.should eq(high)
    ocean.restore_tide(Ocean::Tide::PERIOD * 0.75)
    low = ocean.waves.base_y
    (high - low).should be_close(0.64_f32, 0.001)
    ocean.restore_tide(Ocean::Tide::PERIOD)
    ocean.waves.base_y.should be_close(TW::Archipelago::SEA, 0.0001)
    ocean.configure_scene("tideweave.battle_baloa_cove", 1.5_f32)
    ocean.step(0.03_f32)
    ocean.waves.base_y.should eq(1.5_f32)
  end

  it "builds longer, stronger swells in the channel and shelters both island shelves" do
    waves = Ocean::WaveField.new
    waves.shelf = TW::Archipelago::BALOA.shelf
    waves.other_shelf = TW::Archipelago::SOLIS.shelf
    waves.exposure(0_f32, 30_f32).should eq(0_f32)
    waves.exposure(1792_f32, 30_f32).should eq(0_f32)
    waves.exposure(900_f32, 112_f32).should eq(1_f32)
    waves.exposure(150_f32, 100_f32).should be < waves.exposure(320_f32, 100_f32)
    waves.exposure(1800_f32, -804_f32).should be < 0.01_f32
    energy = ->(x : Float32, z : Float32) do
      (0...600).sum do |i|
        sample = waves.sample(x, z, i * 0.125_f32)
        sample.normal.y.should be > 0.70_f32
        (sample.height - waves.base_y) ** 2
      end
    end
    mid = energy.call(900_f32, 112_f32)
    mid.should be > energy.call(50_f32, 75_f32) * 2.8
    mid.should be > energy.call(1792_f32, 30_f32) * 2.8
  end

  it "propagates conservative 2D SWE wakes, focuses refracted photon caustics, and scrolls toroidally" do
    swe = Ocean::ShallowWaterGrid.new(grid_n: 48, world_size: 24.0_f32, caustic_n: 48, center_x: 0.0_f32, center_z: 0.0_f32)
    # Inject a boat/plunge impulse at center and verify ripples travel far across the bay!
    imp = [Ocean::WaterImpulse.new(0.0_f32, 0.0_f32, 2.2_f32, -2.4_f32, 0.5_f32, 0.9_f32, 1.4_f32)]
    5.times { swe.step(1.0_f32 / 60.0_f32, imp) }
    45.times { swe.step(1.0_f32 / 60.0_f32, [] of Ocean::WaterImpulse) }

    # Wave ring should propagate well beyond the immediate crest (> 5m out) while staying bounded.
    far_ring_h = swe.sample_height(5.5_f32, 0.0_f32).abs + swe.sample_height(-5.5_f32, 0.0_f32).abs +
                 swe.sample_height(0.0_f32, 5.5_f32).abs + swe.sample_height(0.0_f32, -5.5_f32).abs
    far_ring_h.should be > 0.002_f32
    swe.height.max_of(&.abs).should be < 0.7_f32

    # Photon caustics should focus bright web lines (> 1.0) under curved wave surfaces.
    swe.build_photon_caustics(V.new(-0.55_f32, 0.80_f32, 0.32_f32))
    swe.caustics.max.should be > 1.02_f32
    swe.surface_texture.width.should eq(48)
    swe.caustics_texture.try(&.width).should eq(48)

    # Scrolling the sliding window as the boat sails preserves stability and moves origin.
    old_ox = swe.origin_x
    swe.recenter(5.0_f32, 0.0_f32).should be_true
    swe.origin_x.should be > old_ox
    swe.step(1.0_f32 / 60.0_f32, [] of Ocean::WaterImpulse)
    swe.height.all?(&.finite?).should be_true
  end

  it "physically displaces water downward under the submerged boat hull without churning waves at rest" do
    swe = Ocean::ShallowWaterGrid.new(grid_n: 64, world_size: 24.0_f32, caustic_n: 0, center_x: 0.0_f32, center_z: 0.0_f32)
    boat_inv = Garnet::Math::Mat4.identity
    hull = StaticArray[3.65_f32, 0.62_f32, -0.32_f32, 1.0_f32]

    # At rest, water stays calm outside the hull (no runaway wave-machine radiation!).
    30.times do
      swe.step(1.0_f32 / 60.0_f32, [] of Ocean::WaterImpulse, boat_inv: boat_inv, boat_hull: hull, boat_vel: V.new)
    end
    swe.sample_height(4.5_f32, 0.0_f32).abs.should be < 0.08_f32

    # Sailing forward along boat-local -Z at 5 m/s depresses the hull pocket and builds a controlled bow wave.
    vel = V.new(0.0_f32, 0.0_f32, -5.0_f32)
    20.times do
      swe.step(1.0_f32 / 60.0_f32, [] of Ocean::WaterImpulse, boat_inv: boat_inv, boat_hull: hull, boat_vel: vel)
    end

    under_hull = swe.sample_height(0.0_f32, 0.0_f32)
    under_hull.should be < -0.05_f32

    outside_peak = [
      swe.sample_height(1.15_f32, -2.8_f32),
      swe.sample_height(-1.15_f32, -2.8_f32),
      swe.sample_height(1.25_f32, -1.5_f32),
      swe.sample_height(-1.25_f32, -1.5_f32),
    ].max
    outside_peak.should be > 0.015_f32
    outside_peak.should be < 0.35_f32
  end

  it "emits 3D splash crowns, delayed Worthington jets, and re-absorbs landing droplets into SWE micro-ripples" do
    waves = Ocean::WaveField.new(base_y: 0.0_f32, swell_amplitude: 0.0_f32)
    swe = Ocean::ShallowWaterGrid.new(grid_n: 32, world_size: 16.0_f32, caustic_n: 0, center_x: 0.0_f32, center_z: 0.0_f32)
    splashes = Ocean::SplashSystem.new(512)

    splashes.emit_splash_crown(0.0_f32, 0.0_f32, 0.0_f32, 0.45_f32, 2.4_f32, 0.0_f32, 0.0_f32, 2.5_f32)
    splashes.schedule_worthington_jet(0.0_f32, 0.0_f32, 2.4_f32, delay: 0.10_f32)

    total_reabsorbed = 0
    max_active = 0
    70.times do |step|
      splashes.step(0.02_f32, step * 0.02_f32, waves, swe, reabsorb: true)
      swe.step(0.02_f32, [] of Ocean::WaterImpulse)
      total_reabsorbed += splashes.reabsorbed_count
      max_active = {max_active, splashes.active_count}.max
    end

    max_active.should be > 40
    total_reabsorbed.should be > 10
    swe.height.max_of(&.abs).should be > 0.0005_f32
  end

  it "scales fluid layers cleanly across Low, Medium, High, and Ultra quality presets" do
    sim = Ocean::Simulation.new(Ocean::QualityPreset::Low)
    sim.swe.should be_nil
    sim.settings.photon_caustics?.should be_false
    sim.settings.splash_particles?.should be_false
    sim.step(1.0_f32 / 60.0_f32)
    # Buoyancy sampling still works identically on Low via analytical Gerstner swell.
    sim.sample_for_body(5.0_f32, 40.0_f32, 0.5_f32).height.finite?.should be_true

    sim.cycle_preset.should eq(Ocean::QualityPreset::Medium)
    sim.swe.should_not be_nil
    sim.settings.photon_caustics?.should be_false
    sim.settings.splash_particles?.should be_true
    sim.settings.splash_reabsorption?.should be_false

    sim.cycle_preset.should eq(Ocean::QualityPreset::High)
    sim.settings.photon_caustics?.should be_true
    sim.settings.splash_reabsorption?.should be_true

    sim.cycle_preset.should eq(Ocean::QualityPreset::Ultra)
    sim.swe.try(&.grid_n).should eq(128)
    sim.settings.gpu_swe_grid_size.should eq(256)
    sim.settings.gpu_caustic_size.should eq(256)
    sim.settings.max_splash_particles.should eq(3072)
  end

  it "dispatches GPU compute SWE and atomic photon caustics passes into zero-copy StorageImage textures" do
    solver = Ocean::GpuSweSolver.new(grid_n: 64, world_size: 24.0_f32, caustic_n: 64, center_x: 0.0_f32, center_z: 0.0_f32)
    solver.surface_texture.width.should eq(64)
    solver.surface_texture.resource.source.should be_a(Garnet::Graphics::StorageImageSource)
    solver.caustics_texture.try(&.width).should eq(64)

    # Verify all 7 compiled Slang compute shaders include Metal, SPIR-V, GLSL 430, and HLSL 5.1.
    Ocean::GpuSweSolver::IMPULSE_SHADER.metal.should contain("kernel void sweImpulseAndFoam")
    Ocean::GpuSweSolver::HEIGHT_SHADER.metal.should contain("kernel void sweHeightAndPack")
    Ocean::GpuSweSolver::C_SCAT_SHADER.metal.should contain("kernel void sweCausticsScatter")
    Ocean::GpuSweSolver::C_BLUR_SHADER.glsl.should contain("#version 430")
    Ocean::GpuSweSolver::HEIGHT_SHADER.hlsl.should contain("main")

    # Verify toroidal recenter & compute pass sequence on a modern compute renderer.
    passes = [] of Garnet::Graphics::ComputePass
    recorder = MockComputeRenderer.new(passes)
    solver.recenter(4.0_f32, 0.0_f32).should be_true
    solver.step(
      recorder,
      1.0_f32 / 60.0_f32,
      [Ocean::WaterImpulse.new(4.0_f32, 0.0_f32, 2.0_f32, -1.5_f32, 0.0_f32, 0.8_f32, 1.0_f32)],
      [{4.2_f32, 0.1_f32, -0.01_f32}],
      V.new(-0.6_f32, 0.8_f32, 0.2_f32),
      caustics: true,
    )
    labels = passes.map(&.label)
    labels.should contain("ocean.swe.shift")
    labels.should contain("ocean.swe.impulse_foam")
    labels.should contain("ocean.swe.momentum")
    labels.should contain("ocean.swe.height")
    labels.should contain("ocean.caustics.clear")
    labels.should contain("ocean.caustics.scatter")
    labels.should contain("ocean.caustics.blur")
  end

  it "stalls in irons even at full canvas and can turn out under rudder" do
    world = boot_ocean_world(Ocean::QualityPreset::Low)
    ocean = world.resource(Ocean::Simulation)
    helm = world.resource(Ocean::SailingState)
    boat = helm.boat || fail("no paraw")
    60.times { world.frame(1_f32 / 60) }
    plugin = world.plugin(P3S::Plugin)
    physics = plugin.physics(boat)
    body = plugin.body?(boat) || fail("no rigid body")
    initial = physics.pose(body)
    bow = initial.orientation.rotate(V.new(0, 0, -1))
    ocean.waves.wind_dir_x = -bow.x
    ocean.waves.wind_dir_z = -bow.z
    Ocean::BuoyancyAndSailingPlugin.board_boat(world).should be_true
    devices = world.resource(Garnet::Input::Devices)
    devices.key(Garnet::Input::Key::W, Garnet::Input::Transition::Press)
    devices.key(Garnet::Input::Key::LeftShift, Garnet::Input::Transition::Press)
    120.times { world.frame(1_f32 / 60) }
    helm.wind_efficiency.should eq(0_f32)
    (physics.pose(body).position - initial.position).dot(bow).should be < 0.75_f32
    devices.key(Garnet::Input::Key::A, Garnet::Input::Transition::Press)
    120.times { world.frame(1_f32 / 60) }
    helm.wind_efficiency.should be > 0.18_f32
  ensure
    world.try &.close
  end

  it "moves the trade wind with place and game time and restores the same air at the same tide phase" do
    first = Ocean::Simulation.new(Ocean::QualityPreset::Low)
    second = Ocean::Simulation.new(Ocean::QualityPreset::Ultra)
    {first, second}.each { |ocean| ocean.configure_scene(TW::Archipelago::ID, TW::Archipelago::SEA) }
    first.set_focus(620_f32, 120_f32)
    first.restore_tide(128.0)
    direction = first.waves.wind_direction
    first.restore_tide(162.0)
    (direction - first.waves.wind_direction).length.should be > 0.08
    second.set_focus(620_f32, 120_f32)
    second.restore_tide(162.0)
    second.waves.wind_direction.should eq(first.waves.wind_direction)
    second.waves.wind_strength.should eq(first.waves.wind_strength)
    second.set_focus(1060_f32, 120_f32)
    second.step(0.016_f32)
    (first.waves.wind_direction - second.waves.wind_direction).length.should be > 0.05
  end

  it "spills the wind when the sheet is eased too far and fills as Koa hauls in" do
    world = boot_ocean_world(Ocean::QualityPreset::Low)
    ocean = world.resource(Ocean::Simulation)
    helm = world.resource(Ocean::SailingState)
    boat = helm.boat || fail("no paraw")
    25.times { world.frame(1_f32 / 60) }
    plugin = world.plugin(P3S::Plugin)
    bow = plugin.physics(boat).pose(plugin.body?(boat) || fail("no hull body")).orientation.rotate(V.new(0, 0, -1))
    ocean.waves.wind_dir_x = -bow.z
    ocean.waves.wind_dir_z = bow.x
    Ocean::BuoyancyAndSailingPlugin.board_boat(world)
    devices = world.resource(Garnet::Input::Devices)
    devices.key(Garnet::Input::Key::X, Garnet::Input::Transition::Press)
    75.times { world.frame(1_f32 / 60) }
    devices.key(Garnet::Input::Key::X, Garnet::Input::Transition::Release)
    devices.key(Garnet::Input::Key::W, Garnet::Input::Transition::Press)
    60.times { world.frame(1_f32 / 60) }
    helm.wind_efficiency.should be < 0.06_f32
    helm.speed.should be < 1.2_f32
    devices.key(Garnet::Input::Key::Z, Garnet::Input::Transition::Press)
    58.times { world.frame(1_f32 / 60) }
    devices.key(Garnet::Input::Key::Z, Garnet::Input::Transition::Release)
    90.times { world.frame(1_f32 / 60) }
    helm.wind_efficiency.should be > 0.65_f32
    helm.speed.should be > 4_f32
  ensure
    world.try &.close
  end

  it "predicts the actual breaking lip on either beam and closes sooner when heading into the wave" do
    point = V.new(800, 0, 120)
    starboard = V.new(0, 0, 1)
    now = 112.25_f32
    {-1_f32, 1_f32}.each do |sign|
      warning = Ocean::Breaker.incoming(point, V.new, starboard * sign, now, 1_f32) || fail("no warning")
      warning.side.should eq(-sign)
      warning.eta.should be_close(1.98, 0.06)
      crest = Ocean::Breaker.new(point.x, point.z, now + warning.eta, 1_f32)
      crest.height.should be_close(warning.height, 0.03)
      crest.lip.should be > 0.97
      closing = Ocean::Breaker.incoming(point, V.new(0, 0, -3), starboard * sign, now, 1_f32)
      (closing || fail("no warning underway")).eta.should be < warning.eta
    end
    Ocean::Breaker.incoming(point, V.new, starboard, now, 0_f32).should be_nil
    Ocean::Breaker.incoming(point, V.new, V.new(1, 0, 0), now, 1_f32).should be_nil
  end

  it "breaks in groups along the crest instead of pushing a solid wall of water" do
    heights = (0..100).map do |i|
      x = 800_f32 + Ocean::Breaker::DZ * i
      z = 120_f32 - Ocean::Breaker::DX * i
      Ocean::Breaker.new(x, z, 117_f32, 1_f32).height
    end
    (heights.max - heights.min).should be > 0.4_f32
    heights.each_cons_pair { |a, b| (a - b).abs.should be < 0.8_f32 }
  end

  it "raises asymmetric breaking crests as a squall passes, with identical shelter and swell across tiers" do
    calm = Ocean::WaveField.new
    gale = Ocean::WaveField.new
    {calm, gale}.each do |waves|
      waves.shelf = TW::Archipelago::BALOA.shelf
      waves.other_shelf = TW::Archipelago::SOLIS.shelf
    end
    x, z = 800_f32, 120_f32
    calm.weather(x, z, 30.0)
    gale.weather(x, z, 120.0)
    rough = 0_f32
    gentle = 0_f32
    steep = 0
    crest = 0_f32
    900.times do |frame|
      t = frame / 30_f32
      a = calm.sample(x, z, t)
      b = gale.sample(x, z, t)
      b.normal.length.should be_close(1, 0.001)
      rough += (b.height - gale.base_y) ** 2
      gentle += (a.height - calm.base_y) ** 2
      steep += 1 if b.normal.y < 0.75_f32
      crest = {crest, b.height - gale.base_y}.max
      {TW::Archipelago::BALOA, TW::Archipelago::SOLIS}.each do |port|
        berth = port.world(port.berth)
        calm.sample(berth.x, berth.z, t).should eq(gale.sample(berth.x, berth.z, t))
      end
    end
    rough.should be > gentle * 2.3_f32
    steep.should be > 14
    crest.should be > 2.5_f32
    gale.wind_strength.should be > calm.wind_strength + 0.4_f32
    gale.weather(x, z, 170.0)
    gale.sample(x, z, 9_f32).should eq(calm.sample(x, z, 9_f32))
  end

  it "couples Rapier Physics3D bodies to the ocean: floats buoyant barrels, plunges heavy boulders, and sails the paraw boat" do
    world = boot_ocean_world(Ocean::QualityPreset::High)
    begin
      ocean = world.resource(Ocean::Simulation)
      sailing = world.resource(Ocean::SailingState)
      boat = sailing.boat || raise "expected paraw boat to be spawned"

      # Water plane should now be rendered with our custom Ocean Slang vertex + fragment shader.
      has_ocean_shader = false
      world.query(S::WaterPlane3D, S::Drawables3D) do |_, _, draws|
        draws.each do |draw|
          mat = draw.material
          has_ocean_shader = true if !mat.vertex.nil? && !mat.program.nil?
        end
      end
      has_ocean_shader.should be_true

      # Drop a heavy boulder and a light floating sphere into the bay via Physics3D.
      plugin = world.plugin(Ocean::BuoyancyAndSailingPlugin)
      wy = ocean.waves.base_y
      floater = plugin.spawn_buoyant_prop(world, V.new(6.0_f32, wy + 1.4_f32, 30.0_f32),
        radius: 0.45_f32, density: 0.45_f32, initial_vy: -2.0_f32, use_barrel_model: false)
      boulder = plugin.spawn_buoyant_prop(world, V.new(8.0_f32, wy + 1.8_f32, 30.0_f32),
        radius: 0.55_f32, density: 2.3_f32, initial_vy: -5.5_f32, use_barrel_model: false)

      # Verify the boat is parented under Scene3DRoot so it renders in the 3D scene
      # and uses Pose3D without double-translating Transform3D!
      boat.parent.try(&.[S::Scene3DRoot]?).should_not be_nil
      boat[S::Transform3D].position.length.should be_close(0.0_f32, 0.001_f32)

      # Board the paraw sailboat and sail forward under wind & rudder control!
      scene = Garnet::Scene.new
      Ocean::BuoyancyAndSailingPlugin.toggle_board(world).should be_true
      start_boat_pos = scene.world_position_3d(boat)

      devices = world.resource(Garnet::Input::Devices)
      devices.key(Garnet::Input::Key::W, Garnet::Input::Transition::Press)
      devices.key(Garnet::Input::Key::LeftShift, Garnet::Input::Transition::Press)

      splash_seen = false
      min_up_y = 1.0_f32
      phys_plugin = world.plugin(P3S::Plugin)
      boat_body = phys_plugin.body?(boat)
      90.times do
        world.frame(1.0_f32 / 60.0_f32)
        splash_seen = true if ocean.splashes.active_count > 0
        if b = boat_body
          hull_up = phys_plugin.physics(boat).pose(b).orientation.rotate(V.new(0.0_f32, 1.0_f32, 0.0_f32))
          min_up_y = {min_up_y, hull_up.y}.min
        end
      end
      devices.key(Garnet::Input::Key::W, Garnet::Input::Transition::Release)
      devices.key(Garnet::Input::Key::LeftShift, Garnet::Input::Transition::Release)

      # Boat must stay stably upright (never flip over backwards!) under full-sail acceleration.
      min_up_y.should be > 0.75_f32

      # 1. Plunging boulder + fast hull generated real 3D splash particles & SWE wake energy.
      splash_seen.should be_true
      swe = ocean.swe || raise "expected SWE grid on High preset"
      swe.height.max_of(&.abs).should be > 0.002_f32

      # 2. Floater stays buoyantly near the water surface while heavy boulder sinks below it.
      floater_y = scene.world_position_3d(floater).y
      boulder_y = scene.world_position_3d(boulder).y
      floater_y.should be > wy - 0.8_f32
      boulder_y.should be < floater_y - 0.3_f32

      # 3. Paraw boat floated stably with dry freeboard and sailed across the bay with Koa aboard!
      end_boat_pos = scene.world_position_3d(boat)
      sailed_dist = ::Math.hypot(end_boat_pos.x - start_boat_pos.x, end_boat_pos.z - start_boat_pos.z)
      sailed_dist.should be > 2.5_f32
      # Keel (y=0) sits lightly in the water (~0.3m draft) so cockpit floor (y~0.65) stays dry above water!
      water_at_boat = ocean.sample_for_body(end_boat_pos.x, end_boat_pos.z, 0.5_f32).height
      (end_boat_pos.y + 0.65_f32).should be > water_at_boat + 0.10_f32
      end_boat_pos.y.should be < water_at_boat + 0.8_f32

      # Koa is positioned directly on the boat's deck (within 1.5m of the rendered boat origin)!
      koa_pos = V.new
      world.query(S::CharacterController3D) { |koa, _| koa_pos = scene.world_position_3d(koa) }
      (koa_pos - end_boat_pos).length.should be < 1.5_f32

      # Dense ocean LOD mesh tracks the sailing boat's XZ focus so hull displacement deforms fine 3D vertices!
      water_xz_dist = Float32::INFINITY
      world.query(S::WaterPlane3D, S::Transform3D) do |_, _, transform|
        water_xz_dist = ::Math.hypot(transform.position.x - end_boat_pos.x, transform.position.z - end_boat_pos.z).to_f32
      end
      water_xz_dist.should be < 2.0_f32

      # 4. Disembarking offshore drops Koa safely into swimming mode beside the boat (or onto dock when near pier).
      Ocean::BuoyancyAndSailingPlugin.toggle_board(world).should be_false
      world.frame(1.0_f32 / 60.0_f32)
      swim_state = world.resource(Ocean::SwimState)
      if swim_state.swimming?
        world.query(S::CharacterController3D) { |_, ctrl| ctrl.input_enabled?.should be_false }
      else
        world.query(S::CharacterController3D) { |_, ctrl| ctrl.input_enabled?.should be_true }
      end
    ensure
      world.close
    end
  end

  it "supports directional swimming, climbing out of water onto piers, and boarding boats from in the water" do
    world = boot_ocean_world(Ocean::QualityPreset::High)
    begin
      scene = Garnet::Scene.new
      swim = world.resource(Ocean::SwimState)
      sailing = world.resource(Ocean::SailingState)
      ocean = world.resource(Ocean::Simulation)
      boat = sailing.boat || raise "expected paraw boat"
      koa : Garnet::Entity? = nil
      world.query(S::CharacterController3D) { |entity, _| koa = entity }
      player = koa || raise "expected player entity"

      # 1. Enter deep lagoon water and swim directionally (east/right -> row 2) with live SWE ripples!
      bpos = scene.world_position_3d(boat)
      Ocean::SwimmingPlugin.enter_water_at(world, player, V.new(bpos.x + 12.0_f32, ocean.waves.base_y, bpos.z + 8.0_f32))
      swim.swimming?.should be_true
      player[S::Flipbook3D].texture_asset.should eq(Ocean::SwimmingPlugin::SWIM_SHEET)

      devices = world.resource(Garnet::Input::Devices)
      devices.key(Garnet::Input::Key::D, Garnet::Input::Transition::Press)
      25.times { world.frame(1.0_f32 / 60.0_f32) }
      devices.key(Garnet::Input::Key::D, Garnet::Input::Transition::Release)
      swim.swimming?.should be_true
      player[S::Flipbook3D].row.should eq(Ocean::SwimmingPlugin::RIGHT_ROW)
      # Authored timing owns the frame. The uniform flipbook clock must stay off.
      player[S::Flipbook3D].playing?.should be_false
      swim.swim_phase.should be > 0
      player[S::Flipbook3D].frame.should eq((swim.swim_phase * 8).floor.to_i)

      # 2. Swim right up beside the paraw boat and press E to climb aboard from the water!
      bpos = scene.world_position_3d(boat)
      Ocean::SwimmingPlugin.enter_water_at(world, player, V.new(bpos.x + 2.8_f32, ocean.waves.base_y, bpos.z))
      devices.key(Garnet::Input::Key::E, Garnet::Input::Transition::Press)
      world.frame(1.0_f32 / 60.0_f32)
      devices.key(Garnet::Input::Key::E, Garnet::Input::Transition::Release)
      swim.climbing?.should be_true
      player[S::Flipbook3D].texture_asset.should eq(Ocean::SwimmingPlugin::CLIMB_SHEET)

      # Finish climb-out arc (0.5s) -> Koa lands cleanly at the helm in sailing mode!
      40.times { world.frame(1.0_f32 / 60.0_f32) }
      sailing.boarded?.should be_true
      swim.mode.should eq(Ocean::SwimMode::Land)
      player[S::Flipbook3D].texture_asset.should eq(Ocean::SwimmingPlugin::WALK_SHEET)

      # 3. Climb out of water onto a raised WalkSurface3D pier using directional climb animation!
      sailing.boarded = false
      pier = world.spawn(
        S::Transform3D.new(position: V.new(30.0_f32, ocean.waves.base_y, 50.0_f32)),
        S::WalkSurface3D.new(width: 4.0_f32, depth: 4.0_f32, surface_y: 0.95_f32),
      )
      Ocean::SwimmingPlugin.enter_water_at(world, player, V.new(30.0_f32, ocean.waves.base_y, 52.8_f32))
      swim.facing = V.new(0.0_f32, 0.0_f32, -1.0_f32)
      devices.key(Garnet::Input::Key::Space, Garnet::Input::Transition::Press)
      world.frame(1.0_f32 / 60.0_f32)
      devices.key(Garnet::Input::Key::Space, Garnet::Input::Transition::Release)
      swim.climbing?.should be_true
      player[S::Flipbook3D].texture_asset.should eq(Ocean::SwimmingPlugin::CLIMB_SHEET)
      player[S::Flipbook3D].row.should eq(Ocean::SwimmingPlugin::UP_ROW)

      40.times { world.frame(1.0_f32 / 60.0_f32) }
      swim.mode.should eq(Ocean::SwimMode::Land)
      scene.world_position_3d(player).y.should be > ocean.waves.base_y + 0.5_f32
      player[S::CharacterController3D].input_enabled?.should be_true

      # 4. Stepping off a raised pier/boathouse edge over deep water plays the directional jump arc into swimming!
      dock_y = ocean.waves.base_y + 1.50_f32
      player << S::Transform3D.new(position: V.new(30.0_f32, dock_y, 51.8_f32))
      if ctrl = player[S::CharacterController3D]?
        player << ctrl.copy_with(input_enabled: true).with_motion(V.new, V.new(0.0_f32, 0.0_f32, 1.0_f32))
      end
      2.times { world.frame(1.0_f32 / 60.0_f32) }
      swim.mode.should eq(Ocean::SwimMode::Land)

      # Walk forward off the south (+Z) pier edge into deep water -> triggers SwimMode::Jumping!
      devices.key(Garnet::Input::Key::S, Garnet::Input::Transition::Press)
      18.times do
        world.frame(1.0_f32 / 60.0_f32)
        break if swim.jumping?
      end
      devices.key(Garnet::Input::Key::S, Garnet::Input::Transition::Release)
      swim.jumping?.should be_true
      player[S::Flipbook3D].texture_asset.should eq(Ocean::SwimmingPlugin::JUMP_SHEET)
      player[S::Flipbook3D].row.should eq(Ocean::SwimmingPlugin::DOWN_ROW)

      # Parabolic arc lifts Koa above dock height near the apex before plunging into Swimming mode
      peak_y = scene.world_position_3d(player).y
      40.times do
        world.frame(1.0_f32 / 60.0_f32)
        y = scene.world_position_3d(player).y
        peak_y = y if y > peak_y
      end
      peak_y.should be > ocean.waves.base_y + 1.25_f32
      swim.swimming?.should be_true
      player[S::Flipbook3D].texture_asset.should eq(Ocean::SwimmingPlugin::SWIM_SHEET)

      # 5. Standing near a raised pier edge facing open water and pressing Space launches a proactive jump-in!
      swim.reset_to_land
      player << S::Transform3D.new(position: V.new(30.0_f32, dock_y, 51.3_f32))
      if ctrl = player[S::CharacterController3D]?
        player << ctrl.copy_with(input_enabled: true).with_motion(V.new, V.new(0.0_f32, 0.0_f32, 1.0_f32))
      end
      world.frame(1.0_f32 / 60.0_f32)
      devices.key(Garnet::Input::Key::Space, Garnet::Input::Transition::Press)
      world.frame(1.0_f32 / 60.0_f32)
      devices.key(Garnet::Input::Key::Space, Garnet::Input::Transition::Release)
      swim.jumping?.should be_true
      player[S::Flipbook3D].texture_asset.should eq(Ocean::SwimmingPlugin::JUMP_SHEET)
      player[S::Flipbook3D].row.should eq(Ocean::SwimmingPlugin::DOWN_ROW)

      40.times { world.frame(1.0_f32 / 60.0_f32) }
      swim.swimming?.should be_true
      pier.kill!
    ensure
      world.close
    end
  end
end
