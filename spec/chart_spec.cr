require "spec"
require "garnet-engine/default_plugins"
require "garnet-model-gltf"
require "../handlers"
require "../hud"
require "../archipelago/navigation"

private alias Atlas = Garnet::Examples::Tideweave::Archipelago

private def sea_pixel?(chart, image, point)
  x, z = chart.project(point)
  i = z.to_i * image.row_stride + x.to_i * 4
  image.bytes[i + 2] > image.bytes[i + 1]
end

describe "Tideweave's sea chart" do
  it "wraps from the first port to the last spring and pins its world coordinates" do
    book = Atlas::Journal.new
    book.chart_open = true
    book.select(-1)
    book.selected.site.id.should eq("spring")
    book.toggle_pin
    book.pin.try(&.position).should eq(Atlas::SOLIS.world(Atlas::SPRING))
    book.dirty?.should be_true
    book.chart_open = true
    book.select(1)
    book.selected.site.id.should eq("baloa")
    book.restore_pin("retired-site")
    book.pin.should be_nil
  end

  it "looks up just the islands in reach even across negative sectors in a large chart" do
    islands = Array.new(1024) do |i|
      Atlas::BALOA.copy_with(id: "island-#{i}", x: (i - 500) * 6144, z: -6144)
    end
    index = Atlas::IslandIndex.new(islands, 1344)
    index.nearby(Atlas::V.new(-1, 0, -6145)).map(&.id).should eq(["island-500"])
    index.nearby(Atlas::V.new(0, 0, -6144)).map(&.id).should eq(["island-500"])
    index.nearby(Atlas::V.new(-6144, 0, -6144)).map(&.id).should eq(["island-499"])
    index.nearby(Atlas::V.new(3072, 0, -6144)).should be_empty
    point = Atlas::V.new(Atlas::BALOA.max_x + 1344, 0, -6144 + Atlas::BALOA.max_z + 1344)
    index.nearby(point).map(&.id).should eq(["island-500"])
    # The same array is reused between lookups inside a sector.
    index.nearby(point).same?(index.nearby(point + Atlas::V.new(1, 0, 1))).should be_true
  end

  it "projects both island bounds and the fairway at the same scale, with north up" do
    chart = Atlas::Projection.new
    Atlas::ISLANDS.each do |island|
      island.sites.each do |place|
        x, y = chart.project(island.world(place.at))
        x.should be > 0
        y.should be > 0
        x.should be < Atlas::Projection::WIDTH
        y.should be < Atlas::Projection::HEIGHT
      end
    end
    start = chart.project(Atlas::SEA_LANE.first)
    finish = chart.project(Atlas::SEA_LANE.last)
    (finish[0] - start[0]).should be > 500
    (finish[1] - start[1]).abs.should be < 1
    chart.project(Atlas::CAVE)[1].should be < start[1]
    chart.project(Atlas::SOLIS.world(Atlas::SPRING))[1].should be < finish[1]
    image = chart.paint
    sea_pixel?(chart, image, Atlas::SEA_LANE[3]).should be_true
    sea_pixel?(chart, image, Atlas::WOOD).should be_false
    sea_pixel?(chart, image, Atlas::SOLIS.world(Atlas::VENTO)).should be_false
  end

  it "uses compass directions and correct distances for the outbound and homeward courses" do
    vector = Atlas::SEA_LANE.last - Atlas::SEA_LANE.first
    Atlas::Navigation.bearing(vector).should eq("E")
    Atlas::Navigation.bearing(vector * -1_f32).should eq("W")
    Atlas::Navigation.bearing(Atlas::V.new(0, 0, -4)).should eq("N")
    Atlas::Navigation.distance(vector.length).should eq("1.79 km")
    Atlas::Navigation.distance(12.1_f32).should eq("12 m")
  end
end
