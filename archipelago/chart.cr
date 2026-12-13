require "../game_files"
require "../sea_state"
require "garnet-math"

module Garnet::Examples::Tideweave::Archipelago
  alias V = Garnet::Math::Vec3

  ID   = "tideweave.archipelago"
  SEA  = -0.32_f32
  CELL =        64
  ROOT = GameFiles::ROOT

  # Coordinates in an island's plans are local to its port. Only the
  # archipelago chart, steering and save file use absolute coordinates.
  record Site, id : String, name : String, at : V, radius : Float32, hint : String
  record Island, id : String, district : String, x : Int32, z : Int32,
    min_x : Int32, max_x : Int32, min_z : Int32, max_z : Int32,
    dock : V, berth : V, sites : Array(Site), trails : Array(Array(V)) do
    def world(local : V) : V
      V.new(x + local.x, local.y, z + local.z)
    end

    def local(point : V) : V
      V.new(point.x - x, point.y, point.z - z)
    end

    def solis? : Bool
      id == "solis"
    end

    def shelf : Ocean::Shelf
      if solis?
        Ocean::Shelf.new(x.to_f32, z - 397_f32, 414_f32, 0.80_f32)
      else
        Ocean::Shelf.new(x.to_f32, z - 157_f32, 172_f32, 0.76_f32)
      end
    end
  end

  # Heights along a trail grade the actual terrain, including the switchbacks.
  # Shared junctions and plaza levels are authored once.
  FORK        = V.new(-24, 14, -111)
  NIPA        = V.new(-118, 0.62, -158)
  BOARDWALK   = NIPA + V.new(0, 0.23, 0)
  WALK_LENGTH = 56_f32
  WOOD        = V.new(35, 11, -174)
  CAVE        = V.new(104, 8, -224)
  REEF        = V.new(140, 1.4, -66)

  BALOA = Island.new("baloa", "tideweave.baloa_cove", 0, 0,
    -320, 320, -448, 128, V.new(-6, 1.18, 29), V.new(1, SEA, 31), [
    Site.new("baloa", "Baloa Cove", V.new(-2, 0.35, 8.5), 95_f32, "The north trail divides above the sacred banyan."),
    Site.new("marsh", "Nipa Marsh", NIPA, 51_f32, "Follow the lanterns across the reed beds."),
    Site.new("wood", "Banyan Wood", WOOD, 55_f32, "The blue glass marks the grotto trail."),
    Site.new("grotto", "Tide-Glass Grotto", CAVE, 25_f32, "Listen for the tide beyond the blue pillars."),
    Site.new("reef", "Shell Strand", REEF, 31_f32, "The eastern reef shelters a quiet beach."),
  ], [
    [V.new(-12, 7.7, -80), V.new(-29, 10, -92), FORK],
    [FORK, V.new(-51, 9, -127), V.new(-76, 3, -136), V.new(-88, 0.62, -158), NIPA,
     V.new(-146, 0.62, -158), V.new(-157, 2.2, -184), V.new(-123, 5, -209),
     V.new(-63, 11, -215), V.new(-25, 14, -189), WOOD],
    [FORK, V.new(6, 15, -124), V.new(14, 13, -152), WOOD,
     V.new(68, 10, -192), V.new(100, 8, -200), CAVE],
    [WOOD, V.new(66, 9, -136), V.new(111, 8, -119), V.new(143, 5, -97), REEF],
  ])

  PASS     = V.new(32, 51, -246)
  CROSSING = V.new(-8, 29, -343)
  GROVE    = V.new(-119, 24, -383)
  LIMONARA = V.new(-228, 21, -444)
  VENTO    = V.new(219, 33, -514)
  SPRING   = V.new(-35, 39, -647)

  SOLIS = Island.new("solis", "tideweave.solis_vela", 1792, 0,
    -640, 640, -960, 128, V.new(-6, 0.96, 26), V.new(1, SEA, 30), [
    Site.new("solis", "Port Solis", V.new(8.5, 6.762, -36), 106_f32, "Climb the road east of the citadel to the pass."),
    Site.new("pass", "Cantora Pass", PASS, 65_f32, "Follow the bell arches down to the aqueduct."),
    Site.new("crossing", "Three Arches", CROSSING, 42_f32, "West to Limonara, east to Alto Vento."),
    Site.new("grove", "Vesper Forest", GROVE, 72_f32, "The olive road leads to the citrus market."),
    Site.new("limonara", "Limonara", LIMONARA, 78_f32, "The spring road begins beyond the lemon groves."),
    Site.new("vento", "Alto Vento", VENTO, 80_f32, "The millers keep the eastern ridge road open."),
    Site.new("spring", "Fonte Serena", SPRING, 47_f32, "This spring feeds the cisterns of both towns."),
  ], [
    [V.new(42, 7, -77), V.new(39, 12, -108), V.new(22, 19, -133),
     V.new(-17, 27, -152), V.new(-25, 31, -175), V.new(15, 38, -194),
     V.new(44, 45, -217), PASS, V.new(2, 46, -277), V.new(16, 38, -308), CROSSING],
    [CROSSING, V.new(-52, 27, -376), V.new(-87, 25, -372), GROVE, V.new(-151, 20, -414),
     V.new(-191, 21, -420), LIMONARA],
    [CROSSING, V.new(47, 27, -363), V.new(69, 22, -395), V.new(123, 27, -411),
     V.new(173, 31, -453), V.new(214, 33, -470), VENTO],
    [LIMONARA, V.new(-238, 21, -508), V.new(-187, 28, -571), V.new(-138, 31, -580),
     V.new(-91, 38, -632), SPRING, V.new(35, 45, -665), V.new(102, 42, -616),
     V.new(172, 35, -594), V.new(219, 33, -560), VENTO],
  ])

  ISLANDS = {BALOA, SOLIS}

  # Register each expanded island rectangle once. Per-frame lookup then
  # depends on local density, including where two coasts share a horizon.
  # Floor division keeps the sectors on both sides of zero symmetrical.
  class IslandIndex
    SECTOR = CELL * 8
    @sectors = {} of Tuple(Int32, Int32) => Array(Island)
    @empty = [] of Island

    def initialize(islands, reach : Int32)
      islands.each do |isle|
        left = (isle.x + isle.min_x - reach) // SECTOR
        right = (isle.x + isle.max_x + reach) // SECTOR
        top = (isle.z + isle.min_z - reach) // SECTOR
        bottom = (isle.z + isle.max_z + reach) // SECTOR
        top.upto(bottom) do |row_z|
          left.upto(right) do |x|
            (@sectors[{x, row_z}] ||= [] of Island) << isle
          end
        end
      end
    end

    def nearby(point : V) : Array(Island)
      @sectors[{(point.x / SECTOR).floor.to_i, (point.z / SECTOR).floor.to_i}]? || @empty
    end
  end

  # Port positions own the endpoints, so moving a berth cannot disconnect
  # the helm, the chart and the channel lights.
  class Passage
    getter from : Island
    getter to : Island
    getter points : Array(V)

    def initialize(@from : Island, @to : Island, waypoints : Array(V))
      @points = [from.world(from.berth)] + waypoints + [to.world(to.berth)]
      @points.each_cons_pair do |a, b|
        raise ArgumentError.new("Duplicate waypoints in sea lane") if (a - b).length_squared < 0.01
      end
    end

    def other(port : Island) : Island?
      return @to if port.id == @from.id
      @from if port.id == @to.id
    end

    def nearest(point : V) : Tuple(Float32, Int32)
      best = Float32::INFINITY
      leg = 0
      (@points.size - 1).times do |i|
        a, b = @points[i], @points[i + 1]
        heading = b - a
        t = ((point - a).dot(heading) / heading.length_squared).clamp(0_f32, 1_f32)
        distance = Course.range(point, a + heading * t)
        if distance < best
          leg = i
          best = distance
        end
      end
      {best, leg}
    end

    # Leave both approaches clear. Alternate the lights on opposite
    # sides, with enough room for the paraw to tack through the middle.
    def each_light(&)
      along = 94_f32
      index = 0
      @points.each_cons_pair do |a, b|
        leg = b - a
        length = leg.length
        forward = leg / length
        across = V.new(forward.z, 0, -forward.x)
        while along < length
          pos = a + forward * along + across * (index.even? ? 14_f32 : -14_f32)
          yield pos, index if (pos - @points.last).length > 75
          index += 1
          along += 147
        end
        along -= length
      end
    end
  end

  PASSAGES = [
    Passage.new(BALOA, SOLIS, [V.new(52, SEA, 74), V.new(225, SEA, 94),
                               V.new(736, SEA, 129), V.new(1480, SEA, 102), V.new(1730, SEA, 76)]),
  ]
  SEA_LANE = PASSAGES.first.points
end
