require "spec"
require "../buildings"

describe Garnet::Examples::Tideweave::Buildings do
  it "parses Baloa Cove theme and builds all 5 dynamic building blueprints" do
    root = File.expand_path("..", __DIR__)
    theme_path = File.join(root, "assets/buildings/baloa_archipelago.btheme.json")
    theme = Garnet::Building::BuildingTheme.from_json(File.read(theme_path))
    theme.name.should eq("baloa_archipelago")

    blueprints = %w[
      weaving_longhouse.building.json
      lola_cottage.building.json
      cottage_stilt_coral.building.json
      cottage_shrine.building.json
      cottage_west_bluff.building.json
    ]

    blueprints.each do |file|
      doc = Garnet::Building::BuildingDocument.from_json(File.read(File.join(root, "assets/buildings", file)))
      built = Garnet::Building::BuildingSolver.build(
        doc,
        theme,
        height_sampler: ->(_x : Float32, _z : Float32) { -0.6_f32 },
        water_y: -0.32_f32
      )

      built.wall_mesh.should_not be_nil
      built.roof_mesh.should_not be_nil
      built.floor_mesh.should_not be_nil
      built.props.should_not be_empty
    end
  end
end
