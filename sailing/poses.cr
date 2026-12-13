module Garnet::Examples::Tideweave::Paraw
  # Pixel pivots shared by the animation baker and the live running rigging.
  # All positions are measured from the top left of a 72-pixel cel.
  struct Pose
    getter row : Int32, frame : Int32

    def initialize(@row, @frame)
    end

    SIZE    = 72
    COLUMNS =  8
    ROWS    =  7
    BALANCE =  3
    WALK    =  4
    LEAN    =  5
    PICKUP  =  6

    def seated?
      row < BALANCE
    end

    def pivot
      seated? ? 52 : 64
    end

    def breath
      {0, 0, -1, -1, 0, -1, 0, -1}[frame]
    end

    def stride
      {0, 2, 3, 2, 0, -2, -3, -2}[frame]
    end

    def grip
      case row
      when PICKUP
        { {24, 42}, {21, 49}, {18, 55}, {16, 60}, {19, 56}, {28, 47}, {41, 39}, {49, 33} }[frame]
      when WALK
        {52 - stride.abs // 2, 31 + stride.abs // 2}
      when LEAN
        {52 - (frame * 10 + 3) // 7, 31 + frame // 2}
      else
        { {22, 40}, {21, 39}, {22, 38}, {23, 39}, {24, 41}, {26, 43}, {18, 36}, {19, 35} }[frame]
      end
    end

    def tiller
      return grip unless seated?
      {48 + 6 * (row - 1), 45 + breath}
    end
  end
end
