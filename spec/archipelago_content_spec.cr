require "spec"
require "garnet-graphics-stb"
require "garnet-model-gltf"
require "garnet-behaviors"
require "garnet-engine/default_plugins"
require "../handlers"

private alias WorldMap = Garnet::Examples::Tideweave::Archipelago
private alias Town = Garnet::Examples::Tideweave::Buildings
private alias Props = Garnet::Scene::Components
private alias Point = Garnet::Math::Vec3

private def neighborhood(surface, point, radius = 0)
  parts = [] of Garnet::Entity
  library = WorldMap::Landmarks.new
  world = surface.island.world(point)
  (-radius..radius).each do |row_z|
    (-radius..radius).each do |x|
      coord = Garnet::SceneData::CellCoord.new((world.x / 64).floor.to_i + x, 0, (world.z / 64).floor.to_i + row_z)
      root = Garnet::Entity.new
      WorldMap::Scenery.new(surface, library, coord).populate(root)
      root.children.each { |child| parts << child }
    end
  end
  parts
end

private def features(parts)
  parts.compact_map { |entity| entity[WorldMap::Landmark]?.try(&.kind) }
end

describe "The two island itineraries" do
  it "samples the resident port paint without copying the atlas for every vertex" do
    # Detached cell jobs may still finish after the preceding world closed.
    # GC counters are process-wide, so isolate the tile under measurement.
    deadline = Time.instant + 30.seconds
    until Garnet::Jobs.shared.idle?
      raise "streaming jobs did not settle" if Time.instant > deadline
      sleep 1.millisecond
    end
    WorldMap::ISLANDS.each do |island|
      surface = WorldMap::Landscape.new(island)
      first = surface.terrain_at(0, 0) || fail "no ground at the port"
      before = GC.stats.total_bytes
      second = surface.terrain_at(0, 0) || fail "no ground at the port"
      # Includes the height grid and the new 65×65 splat texture.
      (GC.stats.total_bytes - before).should be < 8 * 1024 * 1024
      second.heights.should eq(first.heights)
    end
  end

  it "floats the marsh lotus pads with the tide and preserves their planted scale and heading" do
    world = Garnet::World.new
    surface = WorldMap::Landscape.new(WorldMap::BALOA)
    coord = Garnet::SceneData::CellCoord.new((WorldMap::NIPA.x / 64).floor.to_i, 0, (WorldMap::NIPA.z / 64).floor.to_i)
    root = Garnet::Entity.new
    WorldMap::Scenery.new(surface, WorldMap::Landmarks.new, coord).populate(root)
    world.adopt(root)
    lotus = root.children.find! { |part| part[WorldMap::Landmark]?.try(&.kind) == :lotus }
    initial = lotus[Props::Transform3D]
    ocean = Garnet::Examples::Tideweave::Ocean::Simulation.new(Garnet::Examples::Tideweave::Ocean::QualityPreset::Low)
    ocean.configure_scene(WorldMap::ID, WorldMap::SEA)
    ocean.waves.swell_amplitude = 0_f32
    tide = Garnet::Examples::Tideweave::Ocean::Tide::PERIOD
    ocean.restore_tide(tide / 4)
    WorldMap::Channel.animate(world, ocean)
    high = lotus[Props::Transform3D].position.y
    ocean.restore_tide(tide * 0.75)
    WorldMap::Channel.animate(world, ocean)
    low = lotus[Props::Transform3D]
    (high - low.position.y).should be_close(0.64, 0.001)
    low.scale.should eq(initial.scale)
    low.rotation.should eq(initial.rotation)
  ensure
    world.try &.close
  end

  it "spans the marsh with a usable boardwalk and cuts a roofed chamber into the grotto" do
    surface = WorldMap::Landscape.new(WorldMap::BALOA)
    marsh = neighborhood(surface, WorldMap::NIPA)
    path = marsh.find! { |part| part[WorldMap::Landmark]?.try(&.kind) == :boardwalk }
    path[Props::WalkSurface3D].width.should be >= 48
    path[Props::Drawables3D].size.should be >= 2
    path[Props::Transform3D].position.y.should be > WorldMap::SEA
    marsh.count { |part| part[Props::Model3D]?.try(&.asset) == "models/prop_reeds.glb" }.should be > 4
    features(marsh).should contain(:nipa)
    features(marsh).should contain(:lotus)
    marsh.each do |part|
      next unless part[WorldMap::Landmark]?.try(&.kind) == :lotus
      point = part[Props::Transform3D].position
      point.y.should be_close(WorldMap::SEA, 0.4)
      surface.height(point.x, point.z).should be < WorldMap::SEA
    end
    grotto = neighborhood(surface, WorldMap::CAVE)
    features(grotto).should contain(:tide_glass)
    grotto.each do |part|
      next unless part[Props::Model3D]?.try(&.asset) == "models/prop_ferns.glb"
      part.has_component?(WorldMap::Canopy).should be_true
    end
    features(grotto).should contain(:grotto_roof)
    grotto.any?(&.has_component?(WorldMap::Canopy)).should be_true
    grotto.any? { |entity| entity.has_component?(Garnet::Physics3D::Scene::Collider) }.should be_true
    neighborhood(surface, WorldMap::WOOD).count { |part| part[Props::Model3D]?.try(&.asset) == "models/tree_sacred_banyan.glb" }.should be > 3
  end

  it "joins the Solis harbor bollards with a walkable stone promenade" do
    surface = WorldMap::Landscape.new(WorldMap::SOLIS)
    blocks = neighborhood(surface, WorldMap::SOLIS.dock, 1).select do |entity|
      entity[WorldMap::Landmark]?.try(&.kind) == :promenade
    end
    blocks.size.should eq(12)
    length = blocks.sum do |block|
      walk = block[Props::WalkSurface3D]
      walk.depth.should be >= 4
      point = block[Props::Transform3D].position
      point.y.should be > WorldMap::SEA
      (point.y - WorldMap::SOLIS.dock.y).abs.should be < 0.3
      walk.width
    end
    length.should be > 108
  end

  it "builds distinct, inhabited, enterable inland towns connected by the pass and aqueduct" do
    surface = WorldMap::Landscape.new(WorldMap::SOLIS)
    features(neighborhood(surface, WorldMap::CROSSING)).should contain(:aqueduct)
    saddle = neighborhood(surface, WorldMap::PASS)
    features(saddle).should contain(:bell_arch)
    features(saddle).should contain(:outcrop)
    features(saddle).should contain(:parapet)
    saddle.each do |part|
      if part[WorldMap::Landmark]?.try(&.kind) == :parapet
        base = surface.island.local(part[Props::Transform3D].position)
        (base.y - surface.height(base.x, base.z)).abs.should be < 0.15
      end
      next unless part.has_component?(Props::Flipbook3D)
      offset = surface.island.local(part[Props::Transform3D].position) - WorldMap::PASS
      (offset - Point.new(-4.18, 0, 2.39)).length.should be > 2.2
    end
    features(neighborhood(surface, WorldMap::SPRING)).should contain(:cistern)
    features(neighborhood(surface, WorldMap::SOLIS.dock)).should contain(:quay)
    {WorldMap::LIMONARA, WorldMap::VENTO}.each do |center|
      town = neighborhood(surface, center, 1)
      features(town).should contain(:mosaic)
      homes = town.compact_map { |part| part[Town::EnterableBuilding]?.try(&.blueprint) }
      homes.size.should be >= 8
      homes.uniq.size.should be >= 4
      homes.each do |plan|
        plan.should contain("solis_composed_v1")
        File.file?(File.join(WorldMap::ROOT, plan)).should be_true
      end
      town.count { |part| part.has_component?(Props::Flipbook3D) && part.has_component?(Garnet::SceneData::TriggerZone) }.should be >= 3
      features(town).should contain(center == WorldMap::VENTO ? :windmill : :citrus_stall)
      town.each do |part|
        next unless model = part[Props::Model3D]?
        File.file?(File.join(WorldMap::ROOT, "assets", model.asset)).should be_true
      end
    end
  end

  it "regenerates identical forest cells and leaves the travel corridor free of trunks" do
    surface = WorldMap::Landscape.new(WorldMap::SOLIS)
    visits = Array.new(2) do
      neighborhood(surface, WorldMap::GROVE).compact_map do |part|
        next unless tree = part[Props::Model3D]?
        next unless tree.asset.includes?("tree_")
        point = surface.island.local(part[Props::Transform3D].position)
        surface.road(point.x, point.z)[0].should be > 3_f32
        {tree.asset, point}
      end
    end
    visits.first.size.should be >= 20
    visits.first.should eq(visits.last)
  end
end
