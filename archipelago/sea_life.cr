require "./marine_models"
require "./course"

module Garnet::Examples::Tideweave::Archipelago
  struct MarineAnimal < Garnet::Component
    getter kind : Symbol

    def initialize(@kind : Symbol)
    end
  end

  # A short visit to the wake. Animals steer in world space and have
  # limited acceleration. The formation is a target, not a boat attachment.
  class Swimmer
    alias Q = Garnet::Math::Quaternion
    getter entity : Garnet::Entity
    getter kind : Symbol
    getter position : V
    getter velocity : V
    getter? airborne : Bool = false
    @phase : Float32
    @swim : Float32
    @leap_at : Float32
    @air_time = 0_f32
    @launch_y = 0_f32
    @lift = 0_f32
    @ripple = 0_f32
    @pace : Float32
    @scale : Float32
    @line : Float32
    @lag : Float32
    @shark : Bool

    def initialize(world, root, @kind : Symbol, @model : MarineModel, index, rng, boat, @side : Float32, forward, across, speed)
      @shark = @kind == :shark
      @phase = rng.rand.to_f32 * 6.28_f32
      @swim = rng.rand.to_f32
      @pace = @shark ? 0.89_f32 : 2.6_f32 + rng.rand.to_f32
      @scale = @shark ? 3.85_f32 : 0.83_f32 + rng.rand.to_f32 * 0.31_f32
      @line = @shark ? 0_f32 : (index % 3 - 1) * 1.02_f32
      @lag = @shark ? 0_f32 : (index // 3) * 1.26_f32 + (index % 3) * 0.49_f32
      @leap_at = 5.3_f32 + @lag * 0.44_f32 + rng.rand.to_f32 * 2_f32
      @position = boat + forward * (-6_f32 - @lag) + across * (@side * (17_f32 + @line)) - V.new(0, 2.6, 0)
      @velocity = forward * speed
      @entity = world.spawn(MarineAnimal.new(@kind), S::Transform3D.new(position: @position, scale: @scale),
        @model.pose(@swim), parent: root)
    end

    def move(ocean, boat, forward, across, speed, age, away, dt)
      desired = target(boat, forward, across, age, away)
      steer(desired, boat, forward, across, speed, dt)
      x, z = @position.x, @position.z
      sample = ocean.sample_for_body(x, z, @shark ? 0.6_f32 : 0.12_f32)
      heading = @velocity.normalized? || forward
      slope = sample.grad_x * heading.x + sample.grad_z * heading.z
      pitch = ::Math.atan(slope).to_f32
      y = sample.height - depth(age, away)
      if @shark
        disturb(ocean, sample.height, dt) if sample.height - y < 0.52
      else
        y, pitch = leap(ocean, sample.height, y, pitch, age, away, dt)
      end
      @position = V.new(x, y, z)
      @swim = (@swim + dt * (@pace + @velocity.length * 0.069_f32)) % 1_f32
      roll = 0.09_f32 * ::Math.sin(@phase + age * 2.1_f32).to_f32
      rotation = Q.euler(yaw: Course.bearing(heading), pitch: pitch, roll: roll)
      @entity << S::Transform3D.new(position: @position, rotation: rotation, scale: @scale)
      @entity << @model.pose(@swim)
    end

    private def target(boat, forward, across, age, away)
      weave = ::Math.sin(age * 0.8_f32 + @phase).to_f32
      run = ::Math.sin(age * 0.47_f32 + @phase).to_f32
      lateral = 5.4_f32 + @line + weave * (@shark ? 1.02_f32 : 0.38_f32)
      # Let a turn ripple from the lead fish down the school. Steering
      # limits acceleration and carries swimmers through each change.
      lateral += 1.36_f32 * ::Math.sin(age * 1.55_f32 - @lag * 0.43_f32).to_f32 unless @shark
      reach = (@shark ? 0.7_f32 : 3.9_f32) + run * (@shark ? 3.2_f32 : 0.64_f32) - @lag
      boat + forward * (reach + 3_f32 * away) + across * (@side * (lateral + away * 17_f32))
    end

    private def steer(target, boat, forward, across, speed, dt)
      delta = target - @position
      aim = forward * speed + V.new(delta.x, 0, delta.z) * 1.46_f32
      # A paraw may turn into the formation. Prefer the open water outboard.
      lateral = (@position - boat).dot(across) * @side
      aim += across * ((3.6_f32 - lateral).clamp(0_f32, 2_f32) * 4_f32 * @side)
      change = aim - @velocity
      @velocity += limit(change, (@shark ? 5.2_f32 : 8.4_f32) * dt)
      @velocity = limit(@velocity, 11.7_f32)
      @position += @velocity * dt
    end

    private def limit(vector, speed)
      vector.length_squared > speed * speed ? vector.normalized * speed : vector
    end

    private def depth(age, away)
      dive = {(1_f32 - age / 4.5_f32).clamp(0_f32, 1_f32), away}.max
      bob = ::Math.sin(age * 1.42_f32 + @phase).to_f32
      (@shark ? 0.325_f32 + 0.12_f32 * bob : 0.165_f32 + 0.084_f32 * bob) + 3.8_f32 * dive * dive
    end

    # Ballistic short skips. Each fish rejoins the actual moving surface,
    # including when a following wave reaches it sooner than expected.
    private def leap(ocean, water, y, pitch, age, away, dt)
      if !@airborne && age >= @leap_at && away.zero?
        @airborne = true
        @launch_y = water
        @air_time = 0_f32
        @lift = 3.12_f32 + @phase * 0.17_f32
        @leap_at = age + 3.7_f32 + @phase * 0.39_f32
      end
      return {y, pitch} unless @airborne
      @air_time += dt
      vy = @lift - Ocean::WaveField::GRAVITY * @air_time
      apex = @launch_y + (@lift + vy) * 0.5_f32 * @air_time
      if (vy < 0 && apex <= water) || @air_time > 1.2
        @airborne = false
        disturb(ocean, water, dt)
        return {y, pitch}
      end
      {apex, ::Math.atan2(vy, {@velocity.length, 0.1_f32}.max).to_f32}
    end

    private def disturb(ocean, y, dt)
      @ripple -= dt
      return if @shark && @ripple > 0
      @ripple = 0.22_f32
      x, z = @position.x, @position.z
      if ocean.settings.swe_enabled?
        ocean.queue_impulse(Ocean::WaterImpulse.new(x, z, 0_f32, -0.86_f32, 0_f32,
          @shark ? 0.41_f32 : 0.22_f32, @shark ? 0.15_f32 : 0.29_f32))
      end
      return if @shark || !ocean.settings.splash_particles?
      ocean.splashes.emit_splash_crown(x, y, z, 0.13_f32, 0.51_f32,
        @velocity.x * 0.3_f32, @velocity.z * 0.3_f32, 0.63_f32)
    end
  end

  class SeaLife
    getter members = [] of Swimmer
    @models = {} of Symbol => MarineModel
    @rng : Random::PCG32
    @wait : Float32
    @age = 0_f32
    @visit = 0
    @duration = 0_f32

    def initialize(seed : UInt64 = 0x5EA11FE_u64)
      @rng = Random.new(seed)
      @wait = 8_f32 + @rng.rand.to_f32 * 8_f32
    end

    def clear : Nil
      @members.each { |animal| animal.entity.kill! unless animal.entity.dead? }
      @members.clear
    end

    def update(world, root, ocean, point : V?, yaw, speed, seconds) : Nil
      if !point || !root || root.dead? || ocean.battle_water_mode?
        clear unless @members.empty?
        return
      end
      dt = seconds.clamp(0_f32, 0.1_f32)
      return if dt <= 0
      exposure = ocean.waves.exposure(point.x, point.z)
      if @members.empty?
        return if exposure < 0.12_f32 || speed < 1.8_f32
        @wait -= dt
        return if @wait > 0
      end
      forward = V.new(-::Math.sin(yaw), 0, -::Math.cos(yaw))
      across = V.new(-forward.z, 0, forward.x)
      count = number(ocean.settings.preset)
      if @members.empty?
        arrive(world, root, point, forward, across, speed, count)
      end
      pace(ocean, point, forward, across, speed, dt, count, exposure)
    end

    private def pace(ocean, point, forward, across, speed, dt, count, exposure)
      @age += dt
      @age = {@age, @duration - 5_f32}.max if speed < 0.9 || exposure < 0.04
      if @age >= @duration || @members.first.entity.dead?
        clear
        return
      end
      while @members.size > count
        @members.pop.entity.kill!
      end
      away = (1_f32 - (@duration - @age) / 5_f32).clamp(0_f32, 1_f32)
      @members.each do |animal|
        animal.move(ocean, point, forward, across, speed, @age, away, dt)
      end
    end

    private def number(preset)
      case preset
      when .low?    then 5
      when .medium? then 8
      when .high?   then 12
      else               16
      end
    end

    private def arrive(world, root, boat, forward, across, speed, count)
      @age = 0_f32
      @wait = 26_f32 + @rng.rand.to_f32 * 18_f32
      kind = @visit.even? ? :shoal : :shark
      @visit += 1
      @duration = (kind == :shark ? 24_f32 : 18_f32) + @rng.rand.to_f32 * 4_f32
      side = @rng.rand(2).zero? ? 1_f32 : -1_f32
      model = @models[kind] ||= MarineModel.new(kind == :shark)
      (kind == :shark ? 1 : count).times do |i|
        @members << Swimmer.new(world, root, kind, model, i, @rng, boat, side, forward, across, speed)
      end
    end
  end
end
