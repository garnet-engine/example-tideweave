require "./landmarks"
require "./course"

module Garnet::Examples::Tideweave::Archipelago
  # Navigational marks belong to the water between islands. They have
  # their own streaming range and sample the same moving surface as the
  # outriggers, even when neither port has any resident cells.
  class Channel
    @models = Landmarks.new
    getter cells : D::CellStreamer

    def initialize(registry, root)
      @cells = D::CellStreamer.new(registry, parent: root, cell_size: CELL.to_f32,
        load_radius: 4, max_entities_per_frame: 6)
      buckets = {} of D::CellCoord => Array(Tuple(V, Int32))
      PASSAGES.each do |route|
        route.each_light do |point, index|
          key = @cells.coord_for(point.x, 0_f32, point.z)
          (buckets[key] ||= [] of Tuple(V, Int32)) << {point, index}
        end
      end
      buckets.each { |key, lights| @cells.register_cell(key) { populate(lights) } }
    end

    private def populate(lights)
      cell = Garnet::Entity.new
      lights.each do |point, index|
        light = Garnet::Entity.new
        light << S::Transform3D.new(position: point)
        light << FloatOnWater.new(0.85_f32)
        light << Landmark.new(:channel_light)
        light << @models.fetch(:channel_light)
        cell << light
        next unless index.odd?
        3.times do |i|
          gull = Garnet::Entity.new
          center = point + V.new(0, 0, i * 3)
          gull << S::Transform3D.new(position: center + V.new(13, 8, 0))
          gull << S::Flipbook3D.new(texture_asset: "anim_gull_fly_0.png",
            columns: 1, rows: 1, width: 1.56_f32, height: 1.56_f32)
          gull << Garnet::Behaviors::PerchFlier.new(state: Garnet::Behaviors::PerchFlier::State::Soar,
            orbit_center: center, orbit_angle: i * 0.57_f32, orbit_radius: 13_f32 + i * 2,
            fly_speed: 7.8_f32 + i * 0.56_f32, cruise_height: 7.8_f32 + i * 1.2_f32)
          cell << gull
        end
      end
      D::Instance.new(cell, {} of String => Garnet::Entity)
    end

    FRAMES = {"anim_gull_fly_0.png", "anim_gull_fly_1.png", "anim_gull_fly_2.png", "anim_gull_fly_3.png"}

    def self.animate(world, ocean)
      world.query(Garnet::Behaviors::PerchFlier, S::Flipbook3D) do |entity, bird, sprite|
        next unless bird.perches.empty? && bird.state.soar?
        # Gulls circle the light at different phases, gliding between
        # short bursts of flapping. The sprite sheets for port birds
        # have their own playback state and are left alone.
        step = (ocean.sim_time * 8 + bird.cruise_height * 5).to_i % 16
        asset = FRAMES[step < 8 ? step % 4 : 0]
        flip = ::Math.sin(bird.orbit_angle) > 0
        if sprite.texture_asset != asset || sprite.flip_x? != flip
          entity << sprite.copy_with(texture_asset: asset, flip_x: flip)
        end
      end
      world.query(FloatOnWater, S::Transform3D) do |entity, buoy, transform|
        p = transform.position
        sample = ocean.sample_for_body(p.x, p.z, buoy.radius)
        tilt = Garnet::Math::Quaternion.euler(pitch: -sample.grad_z, roll: sample.grad_x)
        entity << transform.copy_with(position: V.new(p.x, sample.height + buoy.lift, p.z), rotation: tilt * buoy.heading)
      end
    end
  end
end
