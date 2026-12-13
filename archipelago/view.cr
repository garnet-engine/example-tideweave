require "./scenery"

module Garnet::Examples::Tideweave::Archipelago
  # Land keeps the authored follow rig (including interior zoom). At sea
  # the camera swings astern on the shortest arc and ignores hull roll.
  class View
    alias Q = Garnet::Math::Quaternion
    @yaw = 0_f32
    @sailing = 0_f32
    @lift = 0_f32
    @mill_angle = 0_f32
    @inside = 0_f32
    @land_fov : Float32?

    def update(world, state, seconds)
      return if world.resource?(Encounter::TurnRibbon).try(&.active?)
      dt = seconds.clamp(0_f32, 0.1_f32)
      point = world.first?(S::CharacterController3D).try(&.first.[S::Transform3D].position) || return
      helm = world.resource?(Ocean::SailingState)
      target = helm && helm.boarded? ? 1_f32 : 0_f32
      @sailing += (target - @sailing).clamp(-dt * 1.9_f32, dt * 1.9_f32)
      delta = (helm && helm.boarded? ? helm.heading : 0_f32) - @yaw
      @yaw += ::Math.atan2(::Math.sin(delta), ::Math.cos(delta)).to_f32 * (1_f32 - ::Math.exp(-dt * 5_f32))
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

    private def adjust(camera, transform, follow, state, point, dt)
      # Increase elevation only where the ridge on the camera side
      # would hide the walking surface. Keep the same orbit radius.
      needed = 0_f32
      # A slight quartering angle separates Koa from the mast without
      # losing the bow and the destination on opposite tacks.
      yaw = (@yaw + 0.14_f32) * @sailing
      behind = V.new(::Math.sin(yaw), 0, ::Math.cos(yaw))
      # A wider lens at sea reveals the peaks before the port comes into
      # range. Ease the boom inward to preserve the boat's screen size.
      if lens = camera[S::Camera3D]?
        base = @land_fov ||= lens.vertical
        fov = base + (0.708_f32 - base) * @sailing
        if !lens.orthographic? && fov != lens.vertical
          camera << S::Camera3D.perspective(fov, lens.near, lens.far)
        end
      end
      range = follow.offset.length * (1 - @sailing) + 24_f32 * @sailing
      pitch = ::Math.atan2(follow.offset.y, follow.offset.z).to_f32 * (1 - @sailing) + 0.264_f32 * @sailing
      chamber = state.island.local(point) - CAVE
      inside = !state.island.solis? && chamber.x.abs < 8 && -10 < chamber.z < 13 ? 1_f32 : 0_f32
      @inside += (inside - @inside).clamp(-dt * 2.5_f32, dt * 2.5_f32)
      range += (24_f32 - range) * @inside
      pitch += (0.65_f32 - pitch) * @inside
      2.step(to: range.to_i, by: 2) do |distance|
        probe = point + behind * distance.to_f32
        y = state.height(probe.x, probe.z) || next
        angle = ::Math.atan2(y - point.y + 0.36_f32, distance.to_f32).to_f32
        needed = {needed, angle + 0.08_f32 - pitch}.max
      end
      @lift += (needed - @lift) * (1_f32 - ::Math.exp(-dt * (needed > @lift ? 12_f32 : 3_f32)))
      return transform.position if @sailing == 0 && @inside == 0 && @lift < 0.002
      angle = {pitch + @lift, 1.37_f32}.min
      eye = point + behind * (range * ::Math.cos(angle)) + V.new(0, range * ::Math.sin(angle), 0)
      look = Q.axis_angle(Scenery::UP, yaw) * Q.axis_angle(V.new(1, 0, 0), -angle + 0.085_f32 + 0.042_f32 * @sailing)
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
