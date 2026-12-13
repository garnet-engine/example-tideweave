require "spec"
require "../handlers"

private alias Life = Garnet::Examples::Tideweave::Archipelago
private alias Sea = Garnet::Examples::Tideweave::Ocean
private alias WaterPoint = Garnet::Math::Vec3

private def offshore_ocean
  sea = Sea::Simulation.new(Sea::QualityPreset::Low)
  sea.configure_scene(Life::ID, Life::SEA)
  sea.waves.shelf = Life::BALOA.shelf
  sea.waves.other_shelf = Life::SOLIS.shelf
  sea
end

describe "Wildlife in the open channel" do
  it "stays off the pier, approaches a moving hull, keeps pace, breaches and leaves quiet gaps" do
    world = Garnet::World.new
    root = world.spawn
    sea = offshore_ocean
    life = Life::SeaLife.new(1234_u64)
    dt = 0.05_f32
    yaw = (-Math::PI / 2).to_f32
    900.times do
      life.update(world, root, sea, Life::BALOA.berth, yaw, 6_f32, dt)
      life.update(world, root, sea, WaterPoint.new(600, 0, 220), yaw, 0_f32, dt)
    end
    life.members.should be_empty
    arrivals = [] of Symbol
    first = {} of Symbol => Float32
    closest = {} of Symbol => Float32
    following = Hash(Symbol, Int32).new(0)
    leapt = false
    last = nil
    2800.times do |frame|
      point = WaterPoint.new(350 + frame * dt * 6, 0, 215)
      sea.step(dt)
      life.update(world, root, sea, point, yaw, 6_f32, dt)
      life.members.size.should be <= 6
      world.count(Life::MarineAnimal).should eq(life.members.size)
      if animal = life.members.first?
        kind = animal.kind
        distance = Life::Course.range(point, animal.position)
        if kind != last
          arrivals << kind
          first[kind] ||= distance
        end
        closest[kind] = {distance, closest[kind]? || 999_f32}.min
        following[kind] += 1 if distance < 9 && animal.velocity.x > 4
        last = kind
        life.members.each do |member|
          (member.position.z - point.z).abs.should be > 2.25_f32
          leapt = true if member.airborne?
          member.entity[Life::S::Drawables3D].each do |draw|
            draw.skin.should_not be_nil
          end
        end
      else
        last = nil
      end
    end
    arrivals.size.should be <= 4
    {:shark, :shoal}.each do |kind|
      arrivals.should contain(kind)
      first[kind].should be > 12
      closest[kind].should be < 7
      following[kind].should be > 60
    end
    leapt.should be_true
    life.clear
    world.count(Life::MarineAnimal).should eq(0)
  ensure
    world.try &.close
  end

  it "turns the school together as it skips alongside a straight course" do
    world = Garnet::World.new
    root = world.spawn
    sea = offshore_ocean
    life = Life::SeaLife.new(1234_u64)
    # Once it has come abreast, the school should sweep out and back
    # together. Test its centre so individual tail beats cannot pass this.
    offsets = [] of Float32
    present = 0
    600.times do |frame|
      point = WaterPoint.new(730, 0, -frame * 0.3)
      life.update(world, root, sea, point, 0_f32, 6_f32, 0.05_f32)
      next if life.members.empty?
      present += 1
      next unless (120..250).includes?(present)
      offsets << life.members.sum { |fish| fish.position.x - point.x } / life.members.size
    end
    offsets.size.should eq(131)
    (offsets.max - offsets.min).should be > 1.2_f32
  ensure
    world.try &.close
  end

  it "reclaims a visit on disembarkation and bounds the school by quality" do
    world = Garnet::World.new
    root = world.spawn
    sea = offshore_ocean
    life = Life::SeaLife.new(7_u64)
    sea.apply_preset(Sea::QualityPreset::High)
    400.times do |i|
      life.update(world, root, sea, WaterPoint.new(800, 0, -i * 0.25), 0_f32, 5_f32, 0.05_f32)
      break if life.members.size > 6
    end
    life.members.size.should be > 6
    life.members.size.should be <= 16
    sea.apply_preset(Sea::QualityPreset::Low)
    life.update(world, root, sea, WaterPoint.new(800, 0, -100), 0_f32, 5_f32, 0.05_f32)
    life.members.size.should be <= 6
    life.update(world, root, sea, nil, 0_f32, 0_f32, 0.05_f32)
    life.members.should be_empty
    world.count(Life::MarineAnimal).should eq(0)
  ensure
    world.try &.close
  end
end
