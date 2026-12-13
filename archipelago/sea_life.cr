require "./marine_models"
require "./course"
require "./shark_hunt"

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
    getter hunt : SharkHunt?
    @phase : Float32
    @swim : Float32
    @leap_at : Float32
    @air_time = 0_f32
    @launch_y = 0_f32
    @lift = 0_f32
    @ripple = 0_f32
    @surge = 0_f32
    @pace : Float32
    @scale : Float32
    @line : Float32
    @lag : Float32
    @shark : Bool

    def initialize(world, root, @kind : Symbol, @model : MarineModel, index, rng, boat, @side : Float32, forward, across, speed)
      @shark = @kind == :shark
      @hunt = SharkHunt.new(@side) if @shark
      @phase = rng.rand.to_f32 * 6.28_f32
      @swim = rng.rand.to_f32
      @pace = @shark ? 0.89_f32 : 2.6_f32 + rng.rand.to_f32
      @scale = @shark ? 3.85_f32 : 0.83_f32 + rng.rand.to_f32 * 0.31_f32
      @line = @shark ? 0_f32 : (index % 3 - 1) * 1.02_f32
      @lag = @shark ? 0_f32 : (index // 3) * 1.26_f32 + (index % 3) * 0.49_f32
      @leap_at = 5.3_f32 + @lag * 0.44_f32 + rng.rand.to_f32 * 2_f32
      @position = boat + forward * (-6_f32 - @lag) + across * (@side * (17_f32 + @line)) - V.new(0, 2.6, 0)
      @velocity = forward * (@shark ? {speed, SharkHunt::PACE}.min : speed)
      @entity = world.spawn(MarineAnimal.new(@kind), S::Transform3D.new(position: @position, scale: @scale),
        @model.pose(@swim), parent: root)
    end

    def resume(trail : SharkTrail)
      @position = V.new(trail.x, 0, trail.z)
      @hunt = SharkHunt.new(trail.side, trail.hits)
    end

    def move(ocean, boat, forward, across, speed, age, away, dt, victim, safe)
      if hunt = @hunt
        @velocity = hunt.swim(@position, @velocity, boat, forward, across, speed, victim, safe, dt)
        @position += @velocity * dt
      else
        desired = target(boat, forward, across, age, away)
        steer(desired, boat, forward, across, speed, dt)
      end
      x, z = @position.x, @position.z
      sample = ocean.sample_for_body(x, z, @shark ? 0.6_f32 : 0.12_f32)
      heading = facing(forward, dt)
      slope = sample.grad_x * heading.x + sample.grad_z * heading.z
      pitch = ::Math.atan(slope).to_f32
      y = sample.height - depth(age, away)
      if @shark
        disturb(ocean, sample.height, dt, heading) if sample.height - y < 0.52
      else
        y, pitch = leap(ocean, sample.height, y, pitch, age, away, dt)
      end
      @position = V.new(x, y, z)
      @swim = (@swim + dt * (@pace + @surge + @velocity.length * 0.069_f32)) % 1_f32
      roll = 0.09_f32 * ::Math.sin(@phase + age * 2.1_f32).to_f32
      rotation = Q.euler(yaw: Course.bearing(heading), pitch: pitch, roll: roll)
      @entity << S::Transform3D.new(position: @position, rotation: rotation, scale: @scale)
      @entity << @model.pose(@swim)
    end

    # Surface, pivot and beat the tail before lunging. The silhouette
    # gives the same warning with spray and local waves turned off.
    private def facing(forward, dt)
      heading = @velocity.normalized? || forward
      hunt = @hunt || return heading
      if aim = hunt.strike_direction(@position)
        @surge = {@surge + dt * 2.8_f32, 1_f32}.min
        heading.lerp(aim, @surge).normalized? || aim
      else
        @surge = {@surge - dt * 2.4_f32, 0_f32}.max
        heading
      end
    end

    private def target(boat, forward, across, age, away)
      weave = ::Math.sin(age * 0.8_f32 + @phase).to_f32
      run = ::Math.sin(age * 0.47_f32 + @phase).to_f32
      lateral = 5.4_f32 + @line + weave * 0.38_f32
      # Let a turn ripple from the lead fish down the school. Steering
      # limits acceleration and carries swimmers through each change.
      lateral += 1.36_f32 * ::Math.sin(age * 1.55_f32 - @lag * 0.43_f32).to_f32
      reach = 3.9_f32 + run * 0.64_f32 - @lag
      boat + forward * (reach + 3_f32 * away) + across * (@side * (lateral + away * 17_f32))
    end

    private def steer(target, boat, forward, across, speed, dt)
      delta = target - @position
      aim = forward * speed + V.new(delta.x, 0, delta.z) * 1.46_f32
      # A paraw may turn into the formation. Prefer the open water outboard.
      lateral = (@position - boat).dot(across) * @side
      aim += across * ((3.6_f32 - lateral).clamp(0_f32, 2_f32) * 4_f32 * @side)
      change = aim - @velocity
      @velocity += limit(change, 8.4_f32 * dt)
      @velocity = limit(@velocity, 11.7_f32)
      @position += @velocity * dt
    end

    private def limit(vector, speed)
      vector.length_squared > speed * speed ? vector.normalized * speed : vector
    end

    private def depth(age, away)
      dive = {(1_f32 - age / 4.5_f32).clamp(0_f32, 1_f32), away}.max
      bob = ::Math.sin(age * 1.42_f32 + @phase).to_f32
      normal = (@shark ? 0.325_f32 + 0.12_f32 * bob : 0.165_f32 + 0.084_f32 * bob) + 3.8_f32 * dive * dive
      normal + (0.08_f32 - normal) * @surge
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

    private def disturb(ocean, y, dt, heading = nil)
      @ripple -= dt
      return if @shark && @ripple > 0
      @ripple = 0.22_f32
      x, z = @position.x, @position.z
      if ocean.settings.swe_enabled?
        ocean.queue_impulse(Ocean::WaterImpulse.new(x, z, 0_f32, -0.86_f32, 0_f32,
          @shark ? 0.41_f32 : 0.22_f32, @shark ? 0.15_f32 : 0.29_f32))
      end
      return unless ocean.settings.splash_particles?
      if heading
        return unless @surge > 0.65_f32
        tail = @position - heading * 1.36_f32
        ocean.splashes.emit_splash_crown(tail.x, y, tail.z, 0.27_f32, 1.5_f32,
          @velocity.x * 0.3_f32, @velocity.z * 0.3_f32, 0.63_f32)
      else
        ocean.splashes.emit_splash_crown(x, y, z, 0.13_f32, 0.51_f32,
          @velocity.x * 0.3_f32, @velocity.z * 0.3_f32, 0.63_f32)
      end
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
    property resume : SharkTrail?

    def snapshot : SharkTrail?
      return @resume if @members.empty?
      chase = hunt || return
      return if chase.phase.leave?
      position = @members.first.position
      SharkTrail.new(position.x, position.z, chase.side, chase.hits, @duration - @age)
    end

    def initialize(seed : UInt64 = 0x5EA11FE_u64)
      @rng = Random.new(seed)
      @wait = 8_f32 + @rng.rand.to_f32 * 8_f32
    end

    def clear : Nil
      @members.each { |animal| animal.entity.kill! unless animal.entity.dead? }
      @members.clear
    end

    def hunt
      @members.first?.try(&.hunt)
    end

    def update(world, root, ocean, point : V?, yaw, speed, seconds, *, victim : V? = nil, safe = false) : Nil
      if !point || !root || root.dead? || ocean.battle_water_mode?
        clear unless @members.empty?
        return
      end
      dt = seconds.clamp(0_f32, 0.1_f32)
      return if dt <= 0
      # Loading a voyage may precede the first fixed ocean step. Until
      # the island shelves exist, zero exposure does not mean a harbor.
      return unless ocean.waves.shelf
      exposure = ocean.waves.exposure(point.x, point.z)
      return unless visit?(exposure, speed, victim, safe, dt)
      forward = V.new(-::Math.sin(yaw), 0, -::Math.cos(yaw))
      across = V.new(-forward.z, 0, forward.x)
      count = number(ocean.settings.preset)
      if @members.empty?
        arrive(world, root, point, forward, across, speed, count, !victim.nil?)
        if trail = @resume
          @members.first.resume(trail)
          @age = 4.5_f32
          @duration = @age + trail.remaining
          @resume = nil
        end
      end
      pace(ocean, point, forward, across, speed, dt, count, exposure, victim, safe)
    end

    private def visit?(exposure, speed, victim, safe, dt)
      return true if !@members.empty? || @resume
      return false if exposure < 0.12_f32 || safe || (speed < 1.8_f32 && !victim)
      @wait -= dt
      @wait <= 0
    end

    private def pace(ocean, point, forward, across, speed, dt, count, exposure, victim, safe)
      @age += dt
      chase = hunt
      @age = {@age, @duration - 5_f32}.max if (!chase && speed < 0.9) || exposure < 0.04
      @age = {@age, @duration - 3_f32}.max if chase.try(&.phase.leave?)
      if @age >= @duration || @members.first.entity.dead?
        clear
        return
      end
      while @members.size > count
        @members.pop.entity.kill!
      end
      # A charge that has already been signalled must finish at the
      # surface, even if the visit would normally end halfway through it.
      if exposure >= 0.04 && chase.try(&.charging?)
        @duration = {@duration, @age + 5_f32}.max
      end
      away = (1_f32 - (@duration - @age) / 5_f32).clamp(0_f32, 1_f32)
      @members.each do |animal|
        animal.move(ocean, point, forward, across, speed, @age, away, dt, victim, safe)
      end
      # Give the shark a surface pass after capsizing a boat. The sailor
      # can still climb while it circles. This extension only happens on
      # contact, never while the player is steering clear of the charge.
      @duration = {@duration, @age + 9_f32}.max if chase.try(&.struck?)
    end

    private def number(preset)
      case preset
      when .low?    then 5
      when .medium? then 8
      when .high?   then 12
      else               16
      end
    end

    private def arrive(world, root, boat, forward, across, speed, count, swimming)
      @age = 0_f32
      @wait = 26_f32 + @rng.rand.to_f32 * 18_f32
      kind = @visit.even? && !swimming && !@resume ? :shoal : :shark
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
