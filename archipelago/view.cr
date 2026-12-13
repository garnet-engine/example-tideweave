require "./scenery"

module Garnet::Examples::Tideweave::Archipelago
  # Land keeps the authored follow rig (including interior zoom). At sea
  # the camera swings astern on the shortest arc and ignores hull roll.
  class View
    alias Q = Garnet::Math::Quaternion
    @yaw = 0_f32
    @sailing = 0_f32
    @quarter = 0_f32
    @rough = 0_f32
    @recovery = 0_f32
    @swimming = 0_f32
    @lift = 0_f32
    @mill_angle = 0_f32
    @inside = 0_f32
    @land_fov : Float32?

    def update(world, state, seconds)
      return if world.resource?(Encounter::TurnRibbon).try(&.active?)
      dt = seconds.clamp(0_f32, 0.1_f32)
      point = world.first?(S::CharacterController3D).try(&.first.[S::Transform3D].position) || return
      track_boat(world.resource(Ocean::SailingState), world.resource(Ocean::SwimState), state, point, dt)
      @mill_angle = (@mill_angle + dt * 0.37_f32) % (2_f32 * ::Math::PI.to_f32)
      world.query(Landmark, S::Transform3D) do |e, marker, transform|
        next unless marker.kind == :canvas_sails
        e << transform.copy_with(rotation: Q.axis_angle(V.new(0, 0, 1), @mill_angle))
      end
      if rig = world.first?(S::CameraFollow3D, S::Transform3D)
        camera, follow, transform = rig
        eye = adjust(camera, transform, follow, state, point, dt)
        clear_sightline(world, eye, point)
      end
    end

    private def track_boat(helm, swim, state, point, dt)
      climbing = swim.climbing? && swim.climb_boards_boat?
      target = helm.aboard? || climbing ? 1_f32 : 0_f32
      rescue_hull = helm.righting.on_keel? || (helm.righting.inverted? && climbing)
      offshore = swim.swimming? && !state.height(point.x, point.z)
      @swimming += ((offshore ? 1_f32 : 0_f32) - @swimming).clamp(-dt * 2.1_f32, dt * 2.1_f32)
      @recovery += ((rescue_hull ? 1_f32 : 0_f32) - @recovery).clamp(-dt * 2.4_f32, dt * 2.4_f32)
      look_across_deck(helm, dt)
      @sailing += (target - @sailing).clamp(-dt * 1.9_f32, dt * 1.9_f32)
      delta = (target > 0 ? helm.heading : 0_f32) - @yaw
      @yaw += ::Math.atan2(::Math.sin(delta), ::Math.cos(delta)).to_f32 * (1_f32 - ::Math.exp(-dt * 5_f32))
      @yaw = 0_f32 if @sailing == 0
    end

    # Look across the deck towards the approaching face. Keeping the
    # eye on the lee quarter prevents a high lip from hiding the boat.
    private def look_across_deck(helm, dt)
      bias = helm.boarded? ? -0.25_f32 * helm.rig.side : 0_f32
      @rough += ((helm.boarded? ? helm.storm : 0_f32) - @rough).clamp(-dt, dt)
      beam = Ocean::Breaker::DX * ::Math.cos(helm.heading) - Ocean::Breaker::DZ * ::Math.sin(helm.heading)
      bias += (0.42_f32 * beam.to_f32 - bias) * @rough
      @quarter += (bias - @quarter).clamp(-dt * 0.47_f32, dt * 0.47_f32)
    end

    private def frame_subject(camera, follow, state, point, dt)
      # A wider lens at sea reveals the peaks before the port comes into
      # range. Ease the boom inward to preserve the boat's screen size.
      if lens = camera[S::Camera3D]?
        base = @land_fov ||= lens.vertical
        fov = base + (0.708_f32 - base) * @sailing
        if !lens.orthographic? && fov != lens.vertical
          camera << S::Camera3D.perspective(fov, lens.near, lens.far)
        end
      end
      range = follow.offset.length * (1 - @sailing) + 21.4_f32 * @sailing
      pitch = ::Math.atan2(follow.offset.y, follow.offset.z).to_f32 * (1 - @sailing) + (0.264_f32 + 0.12_f32 * @rough) * @sailing
      range += (22_f32 - range) * @swimming
      pitch += (0.78_f32 - pitch) * @swimming
      range += (10.5_f32 - range) * @recovery
      pitch += (0.54_f32 - pitch) * @recovery
      chamber = state.island.local(point) - CAVE
      inside = !state.island.solis? && chamber.x.abs < 8 && -10 < chamber.z < 13 ? 1_f32 : 0_f32
      @inside += (inside - @inside).clamp(-dt * 2.5_f32, dt * 2.5_f32)
      range += (24_f32 - range) * @inside
      pitch += (0.65_f32 - pitch) * @inside
      {range, pitch}
    end

    private def adjust(camera, transform, follow, state, point, dt)
      range, pitch = frame_subject(camera, follow, state, point, dt)
      # A slight quartering angle separates Koa from the mast without
      # losing the bow and the destination on opposite tacks.
      yaw = @yaw + @quarter * @sailing
      behind = V.new(::Math.sin(yaw), 0, ::Math.cos(yaw))
      # Increase elevation only where the ridge on the camera side
      # would hide the walking surface. Keep the same orbit radius.
      needed = 0_f32
      2.step(to: range.to_i, by: 2) do |distance|
        probe = point + behind * distance.to_f32
        y = state.height(probe.x, probe.z) || next
        angle = ::Math.atan2(y - point.y + 0.36_f32, distance.to_f32).to_f32
        needed = {needed, angle + 0.08_f32 - pitch}.max
      end
      @lift += (needed - @lift) * (1_f32 - ::Math.exp(-dt * (needed > @lift ? 12_f32 : 3_f32)))
      return transform.position if @sailing == 0 && @swimming == 0 && @recovery == 0 && @inside == 0 && @lift < 0.002
      angle = {pitch + @lift, 1.37_f32}.min
      eye = point + behind * (range * ::Math.cos(angle)) + V.new(0, range * ::Math.sin(angle), 0)
      aim = 0.085_f32 + 0.042_f32 * @sailing - 0.064_f32 * @recovery
      look = Q.axis_angle(Scenery::UP, yaw) * Q.axis_angle(V.new(1, 0, 0), -angle + aim)
      camera << S::Transform3D.new(position: eye, rotation: look)
      eye
    end

    private def clear_sightline(world, eye, point)
      dz = eye - point
      ground = V.new(dz.x, 0, dz.z)
      back = ground.normalized? || return
      distance = ground.length
      slope = (dz.y - 1) / distance
      world.query(Canopy, S::Transform3D) do |part, cover, transform|
        relative = transform.position - point
        depth = relative.dot(back)
        offset = (relative.x * back.z - relative.z * back.x).abs
        # Test the ray from Koa's shoulders to the eye. A tall cypress
        # further down the slope can occlude Koa well outside its crown.
        low = 1 + slope * (depth - cover.radius).clamp(0_f32, distance)
        high = 1 + slope * (depth + cover.radius).clamp(0_f32, distance)
        obscured = depth > -cover.radius && depth < distance + cover.radius &&
                   offset < cover.radius && relative.y <= high && relative.y + cover.reach >= low
        visible = part[S::Visibility]?.try(&.visible?) != false
        part << S::Visibility.new(!obscured) if obscured == visible
      end
    end
  end
end
