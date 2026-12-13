module Garnet::Examples::Tideweave::Ocean
  # Once the floats pass vertical, the capsized boat has a second stable
  # equilibrium. The player is in the water until a climb ends on the keel.
  class Righting
    enum Stage
      Upright
      Overboard
      Keel
      Rope
    end

    getter stage = Stage::Upright
    getter side = 1_f32
    getter crossing = 0_f32
    getter lean = 0_f32
    property move = 0_f32
    property? brace = false

    def inverted?
      !@stage.upright?
    end

    def on_keel?
      @stage.keel? || @stage.rope?
    end

    def taut?
      @stage.rope? && @crossing >= 0.98_f32
    end

    # Port/starboard are reversed on the inverted hull. Measure the walk
    # in the hull frame so the crew stays attached during pitch and roll.
    def foot
      M::Vec3.new(@side * (1.04_f32 * @crossing - 0.52_f32), -0.06_f32, 0.32_f32)
    end

    def capsize(side : Float32)
      @side = side < 0 ? -1_f32 : 1_f32
      slacken
      @stage = Stage::Overboard
    end

    def climb
      @stage = Stage::Keel if @stage.overboard?
    end

    def grab(crossing = 0_f32)
      return unless @stage.keel?
      @stage = Stage::Rope
      @crossing = crossing
    end

    def release
      slacken
      @stage = Stage::Upright
    end

    private def slacken
      @crossing = @lean = @move = 0_f32
      @brace = false
    end

    # Only a rope stretched over the opposite gunwale can transfer the
    # sailor's weight. Letting go of Space before the balance point lets
    # the hull roll back. There is no timer for a successful recovery.
    def leverage(dt : Float32) : Float32
      return 0_f32 unless @stage.rope?
      @crossing = (@crossing - @move * @side * dt * 0.85_f32).clamp(0_f32, 1_f32)
      @lean = (@lean + dt * (taut? && @brace ? 0.94_f32 : -2.8_f32)).clamp(0_f32, 1_f32)
      -@side * @lean * (0.52_f32 + 1.24_f32 * @lean)
    end
  end
end
