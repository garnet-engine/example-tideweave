module Garnet::Examples::Tideweave::Ocean
  # The boat's polar uses true wind, but the cloth sees apparent wind.
  # Angles in degrees, measured from the bow towards the wind source.
  # The sign of the apparent wind chooses which side the boom swings to.
  class SailTrim
    CLOSE   =    6_f32
    EASED   =   82_f32
    WORKING = 0.56_f32
    NO_GO   =       33
    FAST    = 103..119
    DEGREES = (180 / ::Math::PI).to_f32
    getter sheet = 34_f32
    getter target = 34_f32
    getter bearing = 0_f32
    getter boom = 0_f32
    getter canvas = 0_f32
    getter catch = 0_f32
    getter power = 0_f32
    getter side = 1_f32
    getter wind_speed = 0_f32
    property hauling = 0_f32

    def sheet=(angle : Float32)
      @sheet = angle.clamp(CLOSE, EASED)
    end

    def in_irons?
      @bearing.abs <= NO_GO
    end

    # Two efficient broad reaches, a narrow dead zone upwind and less
    # lift when running directly downwind. There is no minimum drive.
    def self.polar(angle : Float32) : Float32
      degrees = angle.abs.to_f32
      case degrees
      when ..NO_GO      then 0_f32
      when ..62         then 0.53_f32 * (degrees - NO_GO) / (62 - NO_GO)
      when ..FAST.begin then 0.53_f32 + 0.47_f32 * (degrees - 62) / (FAST.begin - 62)
      when ..FAST.end   then 1_f32
      else                   1_f32 - 0.59_f32 * (degrees - FAST.end) / (180 - FAST.end)
      end
    end

    def update(waves, bow, right, velocity, throttle, full, guided, dt)
      @wind_speed = waves.wind_strength * 10_f32
      air = waves.wind_direction * @wind_speed
      @bearing = ::Math.atan2(-air.dot(right), -air.dot(bow)).to_f32 * DEGREES
      apparent = air - velocity
      cross = apparent.dot(right)
      @side = cross < 0 ? -1_f32 : 1_f32 if cross.abs > 0.35_f32
      incidence = ::Math.atan2(cross.abs, -apparent.dot(bow)).to_f32 * DEGREES
      @target = (incidence * 0.48_f32).clamp(CLOSE, EASED)
      # A helmsman tending the marked course can handle the small sail,
      # but hauling the sheet by hand and setting full canvas is faster.
      delta = guided ? (@target - @sheet).clamp(-30_f32 * dt, 30_f32 * dt) : @hauling * 52_f32 * dt
      self.sheet = @sheet + delta
      desired = {throttle, 0_f32}.max * (full ? 1_f32 : WORKING)
      @canvas += (desired - @canvas).clamp(-dt * 3.8_f32, dt * 2.7_f32)
      difference = ((@sheet - @target).abs.to_f32 / 38_f32).clamp(0_f32, 1_f32)
      @catch = 1_f32 - difference * difference * (3_f32 - 2_f32 * difference)
      @power = SailTrim.polar(@bearing) * @catch
      @power = 0_f32 if @wind_speed < 0.01_f32
      @boom += (@side * @sheet - @boom).clamp(-dt * 120_f32, dt * 120_f32)
    end
  end
end
