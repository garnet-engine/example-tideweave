require "./course"

module Garnet::Examples::Tideweave::Archipelago
  # Keep the threat and the animal's location across saves. A mid-charge
  # reload gives the player another warning before the next intercept.
  record SharkTrail, x : Float32, z : Float32, side : Float32, hits : Int32, remaining : Float32 do
    include JSON::Serializable

    def valid?
      x.finite? && z.finite? && x.abs < 1_000_000 && z.abs < 1_000_000 &&
        side.abs == 1 && (0..3).includes?(hits) && 0 < remaining <= 30
    end
  end

  # The animal paces a flank, then commits to one predicted intercept.
  # Steering after the warning moves the outrigger out of its path.
  class SharkHunt
    enum Phase
      Stalk
      LineUp
      Rush
      Circle
      Feed
      Leave
    end

    PACE    = 6.65_f32
    WARNING = 2.05_f32
    DASH    = 10.8_f32
    getter phase = Phase::Stalk
    getter side : Float32
    getter hits = 0
    getter dodges = 0
    getter elapsed = 0_f32
    getter gap = 0_f32
    getter? bitten = false
    getter? struck = false
    @aim = V.new
    @approach = V.new
    @dash = V.new
    @missed = false
    @ahead = 0_f32

    def initialize(@side : Float32, @hits = 0)
    end

    def charging?
      @phase.line_up? || @phase.rush?
    end

    # The snout turns toward the same fixed intercept the rush will use.
    # A course change after this turn can still fool the shark.
    def strike_direction(position)
      return horizontal(@aim - position).normalized? if @phase.line_up?
      @dash.normalized? if @phase.rush?
    end

    def immediate_danger?(exposed)
      charging? || (exposed && !@phase.leave?)
    end

    # Steer in XZ. Contact includes depth so a diving animal can't bite
    # a swimmer from underneath an intervening wave.
    def swim(position, velocity, boat, forward, across, speed, victim, safe, dt)
      @struck = false
      @elapsed += dt
      relative = horizontal(position - boat)
      @gap = relative.length
      if target = victim
        check_bite(position, velocity, target)
        return chase(position, velocity, target, dt) unless @phase.circle? || @phase.leave?
      end
      return velocity if @phase.leave?
      pursue(position, velocity, boat, forward, across, speed, relative, safe, dt)
    end

    private def pursue(position, velocity, boat, forward, across, speed, relative, safe, dt)
      if safe
        change(Phase::Circle) unless @phase.circle?
      elsif @phase.feed?
        change(Phase::Stalk)
      end

      along = relative.dot(forward)
      return leave(velocity, across) if outrun?(speed, along, dt) || @gap > 32 || @dodges >= 2
      if @phase.circle?
        return circle(velocity, relative, forward, across, speed, dt) if @elapsed < 2.8_f32 || safe
        change(Phase::Stalk)
      end
      intercept(position, boat, forward, across, speed, relative.dot(across), along)
      # Commit to the observed course as soon as the warning appears.
      # Following the new flank here would track the player's dodge.
      return steer(velocity, @approach, PACE, 6.8_f32, dt) if @phase.line_up?
      return rush(position, velocity, forward, across, relative, dt) if @phase.rush?
      follow(velocity, relative, forward, across, speed, 6.8_f32, 1.25_f32, dt)
    end

    private def circle(velocity, relative, forward, across, speed, dt)
      # Momentum carries a missed lunge past the predicted position.
      # Start the next pass on the side where the shark surfaces.
      if @missed
        return velocity * (1 - dt * 0.38_f32) if @elapsed < 0.60_f32
        @side = relative.dot(across) > 0 ? 1_f32 : -1_f32
        @missed = false
      end
      follow(velocity, relative, forward, across, speed, 9.6_f32, -2_f32, dt)
    end

    private def check_bite(position, velocity, target)
      delta = target - position
      facing = velocity.normalized? || V.new
      jaw = delta - facing * delta.dot(facing).clamp(0_f32, 1.78_f32)
      @bitten = true if jaw.length_squared <= 0.90_f32
    end

    # A surge down a wave is too brief to break contact. If Koa keeps
    # a lead through several waves, the shark can't line up a flank run.
    private def outrun?(speed, along, dt)
      pulling_away = speed > PACE && along < 1.8_f32
      @ahead = pulling_away ? @ahead + dt : {@ahead - dt, 0_f32}.max
      @ahead >= 4 && along < 0
    end

    private def intercept(position, boat, forward, across, speed, lateral, along)
      if @phase.line_up?
        if @elapsed >= WARNING
          @dash = (horizontal(@aim - position).normalized? || across * -@side) * DASH
          change(Phase::Rush)
        end
      elsif @phase.stalk? && @elapsed > 3.5_f32 && @ahead < 0.4_f32 && lateral.abs < 8.6_f32 && along.abs < 4.1_f32
        @side = lateral < 0 ? -1_f32 : 1_f32
        @approach = forward * speed
        @aim = boat + @approach * (WARNING + 0.60_f32)
        change(Phase::LineUp)
      end
    end

    private def follow(velocity, relative, forward, across, speed, beam, lead, dt)
      goal = forward * lead + across * (@side * beam)
      desired = forward * speed + (goal - relative) * 1.18_f32
      steer(velocity, desired, PACE, 6.8_f32, dt)
    end

    # Use the leading part of the 3.85 m mesh. Only flank contact
    # transfers a rolling moment, never a near miss across the bow.
    private def rush(position, velocity, forward, across, relative, dt)
      next_velocity = steer(velocity, @dash, DASH, 37_f32, dt)
      reach = (next_velocity.normalized? || forward) * 1.72_f32
      nose = relative + reach
      beam = nose.dot(across) * @side
      closing = -next_velocity.dot(across) * @side
      if 0_f32 <= beam <= 2.85_f32 && nose.dot(forward).abs < 2.5_f32 && closing > 2.1
        @hits = {@hits + 1, 3}.min
        @struck = true
        change(Phase::Circle)
        return next_velocity + across * (@side * (closing + 2.4_f32))
      end
      if @elapsed > 1.34_f32 || beam < -1 || (@aim - position - reach).dot(@dash) < 0
        @dodges += 1
        @missed = true
        change(Phase::Circle)
      end
      next_velocity
    end

    private def chase(position, velocity, victim, dt)
      change(Phase::Feed) unless @phase.feed?
      delta = horizontal(victim - position)
      toward = delta.normalized? || V.new
      steer(velocity, toward * PACE, PACE, 10_f32, dt)
    end

    private def horizontal(v)
      V.new(v.x, 0, v.z)
    end

    private def steer(velocity, desired, cap, agility, dt)
      aim = desired.length_squared > cap * cap ? desired.normalized * cap : desired
      turn = aim - velocity
      reach = agility * dt
      velocity + (turn.length_squared > reach * reach ? turn.normalized * reach : turn)
    end

    private def leave(velocity, across)
      change(Phase::Leave)
      velocity * 0.4_f32 + across * (@side * 4_f32)
    end

    private def change(phase)
      @elapsed = 0_f32
      @phase = phase
    end
  end
end
