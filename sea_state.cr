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
