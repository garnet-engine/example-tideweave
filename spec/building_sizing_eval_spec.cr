require "spec"
require "garnet-building"

private alias B = Garnet::Building

describe "Baloa Cove building sizing consistency eval" do
  it "keeps every placed prop consistent with its concept proportions without distortion, clamping, or submerging" do
    project_root = File.expand_path("..", __DIR__)
    theme_path = File.join(project_root, "assets/buildings/baloa_archipelago.btheme.json")
    specs_path = File.join(project_root, "assets/buildings/baloa_concept_proportions.json")

    theme = B::BuildingTheme.from_json(File.read(theme_path))
    specs = Hash(String, B::ConceptProportionSpec).from_json(File.read(specs_path))
    water_y = -0.32_f32

    specs.each do |name, concept_spec|
      doc_path = File.join(project_root, "assets/buildings/#{name}.building.json")
      doc = B::BuildingDocument.from_json(File.read(doc_path))
      # Simulate coastal seabed under water-stilt buildings and dry ground under boulder shrine
      ground = doc.foundation.water_stilts? ? ->(_x : Float32, _z : Float32) { -1.25_f32 } : ->(_x : Float32, _z : Float32) { 0.0_f32 }
      built = B::BuildingSolver.build(doc, theme, height_sampler: ground, water_y: water_y)
      bounds = B::SizingEval.load_bounds_for(built, project_root)
      report = B::SizingEval.evaluate(built, concept_spec, bounds, water_y: water_y)

      unless report.passed?(min_score: 0.90_f32, max_distortion: 1.22_f32)
        summary = report.issues.map(&.message).join("\n  - ")
        fail "#{name} failed sizing eval (overall=#{report.overall_score}, max_distort=#{report.max_aspect_distortion}x, clamps=#{report.clamp_hits}, underwater=#{report.underwater_violations}):\n  - #{summary}"
      end

      report.clamp_hits.should eq(0)
      report.underwater_violations.should eq(0)
      report.max_aspect_distortion.should be <= 1.22_f32
      report.overall_score.should be >= 0.90_f32
    end
  end
end
