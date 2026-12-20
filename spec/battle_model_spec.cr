require "spec"
require "../battle_model"

# Run this spec alone to exercise the editor startup path without the HUD.
describe "Workshop battle models" do
  it "discovers both contracts without constructing or referencing gameplay screens" do
    models = Garnet::UI::Declarative::ModelSchema.names
    models.should contain("tideweave.battle")
    models.should contain("tideweave.loadout")
  end
end
