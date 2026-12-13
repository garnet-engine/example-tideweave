require "./rig_mesh"
require "./poses"

module Garnet::Examples::Tideweave::Paraw
  # The hull supplies the bench or foot position. The camera supplies
  # both sprite axes, so yaw, pitch and heel never turn the cutout.
  class Crew
    SHEET  = "char_koa_sail.png"
    WIDTH  = 1.85_f32
    HEIGHT = 2.38_f32
    getter grip = V.new
    getter tiller = V.new
    getter? holding = false
    @pickup_at : Float32?

    def self.sprite
      S::Flipbook3D.new(texture_asset: SHEET, width: WIDTH, height: HEIGHT,
        columns: Pose::COLUMNS, rows: Pose::ROWS, playing: false)
    end

    def update(actor, helm, seat, time, screen)
      aboard = helm.aboard?
      @pickup_at = nil unless helm.righting.stage.rope?
      actor << S::Visibility.new(aboard) if actor[S::Visibility].visible? != aboard
      return unless aboard

      line = helm.righting
      # Only play the pickup on the transition from balancing. A voyage
      # resumed with the rope already across starts with Koa braced.
      if line.stage.rope? && actor[S::Flipbook3D].row == Pose::BALANCE
        @pickup_at = time
      end
      pose = line.on_keel? ? righting(line, time) : steering(helm, time)
      mirror = line.on_keel? && (pose.row == Pose::BALANCE ? line.side > 0 : line.side < 0)
      @holding = line.stage.rope? && (pose.row != Pose::PICKUP || pose.frame >= 3)
      # The flipbook starts at bottom centre. Offset it down the screen
      # to sit on the thwart or stand on the keel, even when inverted.
      anchor = line.on_keel? ? line.foot : seat - Y * 0.1_f32
      offset = (pose.pivot - Pose::SIZE) * HEIGHT / Pose::SIZE
      origin = anchor + screen.transform_direction(Y) * offset
      actor << S::Transform3D.new(position: origin)
      @grip = origin + socket(screen, pose.grip, mirror)
      @tiller = origin + socket(screen, pose.tiller, mirror)
      show(actor, pose, mirror)
    end

    private def socket(screen, pixel, mirror)
      x, y = pixel
      dx = (x - Pose::SIZE // 2) * WIDTH / Pose::SIZE
      screen.transform_direction(V.new(mirror ? -dx : dx, (Pose::SIZE - y) * HEIGHT / Pose::SIZE, 0))
    end

    private def show(actor, pose, mirror)
      current = actor[S::Flipbook3D]
      return if current.row == pose.row && current.frame == pose.frame && current.flip_x? == mirror
      # The hull advances in post_update, after normal flipbook playback.
      # Sync the UVs now so the hands never lag the sheet or rope by a tick.
      actor.delete(S::Flipbook3D)
      actor << current.with_playback(row: pose.row, frame: pose.frame, flip_x: mirror)
    end

    private def steering(helm, time)
      row = helm.steer < -0.35 ? 0 : (helm.steer > 0.35 ? 2 : 1)
      pull = helm.rig.hauling
      frame = if pull.zero?
                (time * 3).to_i % 4
              else
                (pull < 0 ? 4 : 6) + (time * 6).to_i % 2
              end
      Pose.new(row, frame)
    end

    private def righting(line, time)
      return Pose.new(Pose::BALANCE, (time * 5).to_i % 8) unless line.stage.rope?
      return Pose.new(Pose::LEAN, (line.lean * 7).round.to_i) if line.taut?
      if start = @pickup_at
        frame = ((time - start) * 16).to_i
        return Pose.new(Pose::PICKUP, frame) if 0 <= frame < Pose::COLUMNS
        @pickup_at = nil
      end
      Pose.new(Pose::WALK, (line.crossing * 16).round.to_i % 8)
    end
  end
end
