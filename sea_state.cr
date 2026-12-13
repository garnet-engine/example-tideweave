module Garnet::Examples::Tideweave::Ocean
  # Gameplay time, independent of render frame rate, system clock and water
  # quality. A crossing spans most of one flood or ebb. Phase zero is a
  # rising mean tide, so old saves and new games start at the authored level.
  class Tide
    PERIOD =    720.0
    RANGE  = 0.32_f32

    getter seconds : Float64 = 0.0
    getter height : Float32 = 0_f32

    def seek(seconds : Float64) : Nil
      @seconds = seconds % PERIOD
      @height = RANGE * ::Math.sin(@seconds * (2 * ::Math::PI / PERIOD)).to_f32
    end

    def advance(dt : Float32) : Nil
      seek(@seconds + dt)
    end

    def rising? : Bool
      @seconds < PERIOD / 4 || @seconds >= PERIOD * 0.75
    end

    def stage : String
      return "High tide" if @height > RANGE - 0.01
      return "Low tide" if @height < 0.01 - RANGE
      rising? ? "Rising" : "Falling"
    end
  end

  # The same ellipse generates an island's broad landform and the exposed
  # water outside it. Small coves and headlands stay in the transition band.
  record Shelf, x : Float32, z : Float32, radius : Float32, stretch : Float32 do
    def distance(px : Float32, pz : Float32) : Float32
      ::Math.hypot((px - x) * stretch, pz - z).to_f32 - radius
    end

    def uniforms
      StaticArray[x, z, radius, stretch]
    end
  end
end

module Garnet::Examples::Tideweave::Ocean
  # A band of rain sweeps southeast every three minutes. Its phase is
  # derived from the saved tide, not wall time or the graphics preset.
  struct Squall
    X = 0.001308997_f32
    Z =  0.00241661_f32
    getter angle : Float32
    getter? enabled : Bool

    def initialize(seconds : Float64? = nil)
      @enabled = !seconds.nil?
      @angle = seconds ? ((seconds / 180.0 - 0.45) * 2 * ::Math::PI).to_f32 : 0_f32
    end

    def strength(x : Float32, z : Float32, exposure : Float32) : Float32
      return 0_f32 if !@enabled || exposure <= 0_f32
      band = ::Math.cos(@angle - X * x - Z * z).to_f32
      t = ((band - 0.60_f32) / 0.384_f32).clamp(0_f32, 1_f32)
      t * t * (3_f32 - 2_f32 * t) * exposure
    end

    def uniforms
      StaticArray[@angle, X, Z, @enabled ? 1_f32 : 0_f32]
    end
  end

  # Steepen the leading face of each storm wave by compressing points
  # towards the crest. The GPU maps rest coordinates forward. A buoyancy
  # query knows the final point, so solve the same equation backwards.
  struct Breaker
    record Approach, side : Float32, eta : Float32, height : Float32

    DX    =       0.12_f32
    DZ    =   0.992774_f32
    K     = 0.34906585_f32
    OMEGA =       1.85_f32
    # Keep K * CHOP * AMPLITUDE below the fold in the horizontal map.
    # The grouped high crests rise above the ordinary shoulders.
    AMPLITUDE = 1.85_f32
    CHOP      = 0.94_f32
    LOOKAHEAD = 2.25_f32
    TURN      = 2_f32 * ::Math::PI.to_f32

    getter shift : Float32
    getter height : Float32
    getter slope : Float32
    getter lateral : Float32
    getter orbital : Float32
    getter lip : Float32

    def self.phase_at(x, z, t)
      across = DZ * x - DX * z
      K * (DX * x + DZ * z) - OMEGA * t +
        0.72_f32 * ::Math.sin(0.091_f32 * across - 0.42_f32 * t).to_f32 +
        0.31_f32 * ::Math.sin(0.181_f32 * across + 0.64_f32 * t).to_f32
    end

    # A crest crosses the hull at phase pi/2, where horizontal
    # displacement is zero. Intersect that ridge with our current
    # course. Turning out of its path changes the forecast immediately.
    def self.incoming(point, velocity, right, time, storm) : Approach?
      beam = DX * right.x + DZ * right.z
      return if storm < 0.58_f32 || beam.abs < 0.53_f32
      eta = arrival(point, velocity, time) || return
      p = point + velocity * eta
      peak = new(p.x, p.z, time + eta, storm)
      return if peak.height < 1.28_f32
      Approach.new(beam > 0 ? -1_f32 : 1_f32, eta, peak.height)
    end

    private def self.arrival(point, velocity, time) : Float32?
      start = phase_at(point.x, point.z, time)
      gap = (start - TURN / 4) % TURN
      target = start - gap
      step = LOOKAHEAD / 9
      1.upto(9) do |i|
        dt = i * step
        p = point + velocity * dt
        next_gap = phase_at(p.x, p.z, time + dt) - target
        return dt - step * (-next_gap / (gap - next_gap)) if next_gap <= 0 && next_gap < gap
        gap = next_gap
      end
      nil
    end

    def initialize(x : Float32, z : Float32, time : Float32, storm : Float32)
      # This coordinate does not change during the forward displacement.
      # Two crossing trains bend the lip, a slower one groups the breaks.
      across = DZ * x - DX * z
      long = 0.091_f32 * across - 0.42_f32 * time
      short = 0.181_f32 * across + 0.64_f32 * time
      packet = 0.127_f32 * across + 0.565_f32 * time
      group = 0.84_f32 + 0.16_f32 * ::Math.cos(packet).to_f32
      amplitude = AMPLITUDE * storm * group
      phase = Breaker.phase_at(x, z, time)
      rest = phase
      3.times do
        s = ::Math.sin(rest).to_f32
        c = ::Math.cos(rest).to_f32
        delta = rest + K * CHOP * amplitude * c * (1_f32 + 0.42_f32 * s) - phase
        rest -= (delta / stretch(s, amplitude)).clamp(-0.75_f32, 0.75_f32)
      end
      s = ::Math.sin(rest).to_f32
      c = ::Math.cos(rest).to_f32
      @shift = CHOP * amplitude * c * (1_f32 + 0.42_f32 * s)
      profile = s + 0.22_f32 * (2_f32 * s * s - 1_f32)
      @height = amplitude * profile
      @slope = K * amplitude * c * (1_f32 + 0.88_f32 * s) / stretch(s, amplitude)
      da = -AMPLITUDE * 0.16_f32 * 0.127_f32 * storm * ::Math.sin(packet).to_f32
      dp = 0.06552_f32 * ::Math.cos(long).to_f32 + 0.05611_f32 * ::Math.cos(short).to_f32
      @lateral = profile * da + @slope * (dp / K - CHOP * c * (1_f32 + 0.42_f32 * s) * da)
      @orbital = OMEGA * amplitude * s
      @lip = ((s - 0.52_f32) / 0.48_f32).clamp(0_f32, 1_f32) * storm * group
    end

    private def stretch(s, amplitude)
      1_f32 + K * CHOP * amplitude * (-s + 0.42_f32 * (1_f32 - 2_f32 * s * s))
    end
  end
end
