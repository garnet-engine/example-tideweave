module Garnet::Examples::Tideweave::Archipelago
  # Suppress a repeated hint until the available action actually changes.
  class Prompt
    DELAY    = 0.14_f32
    DURATION =  2.2_f32
    getter remaining = 0_f32
    @action = ""

    def update(action : String, seconds : Float32) : Nil
      if action != @action
        @action = action
        @remaining = action.empty? ? 0_f32 : DELAY + DURATION
      else
        @remaining = {@remaining - seconds, 0_f32}.max
      end
    end

    # Let a quick action finish before offering help.
    def visible?
      0 < @remaining <= DURATION
    end

    def dismiss : Nil
      @remaining = 0_f32
    end
  end

  # Wind is measured from the bow, positive to starboard.
  module Pilot
    def self.turn(angle)
      arc = Ocean::SailTrim::FAST
      return if arc.includes?(angle.abs)
      (angle > 0) == (angle.abs < arc.begin) ? "A" : "D"
    end

    def self.recovery(rope, gap)
      case rope.stage
      when .overboard?
        if gap <= Ocean::SwimmingPlugin::BOAT_BOARD_DIST
          "E   Climb onto keel"
        else
          "Swim to the hull"
        end
      when .keel?
        "E   Grab rope"
      when .rope?
        if rope.taut?
          "Hold Space   Lean out"
        else
          rope.side > 0 ? "Hold A   Cross the keel" : "Hold D   Cross the keel"
        end
      else
        ""
      end
    end

    def self.pulling?(rope)
      rope.stage.rope? && (rope.taut? ? rope.brace? : rope.move * rope.side < 0)
    end

    def self.trim(rig)
      return "Turn out of the wind" if rig.in_irons?
      delta = rig.target - rig.sheet
      return "X   Ease the sheet" if delta > 5
      return "Z   Haul the sheet" if delta < -5
      "Sail trimmed"
    end
  end
end
