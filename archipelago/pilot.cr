module Garnet::Examples::Tideweave::Archipelago
  # Wind is measured from the bow, positive to starboard. Steering left
  # moves the wind marker clockwise on a bow-up dial.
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
          "E   Climb onto the overturned hull"
        else
          "Swim to the overturned boat    /    #{gap.round.to_i} m"
        end
      when .keel?
        "E   Grab the righting rope        G   Let go"
      when .rope?
        if rope.taut?
          "Hold Space   Lean out over the side        G   Let go"
        else
          key = rope.side > 0 ? "A" : "D"
          "Hold #{key}   Pull the rope across the hull        G   Let go"
        end
      else
        ""
      end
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
