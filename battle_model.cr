require "garnet-ui"
require "./encounter"

module Garnet::Examples::Tideweave::HUD
  PARTY_IDS = %w[koa nerea bram]

  # Shared by the game and Workshop. No World, textures or gameplay handlers
  # are created when Workshop inspects the battle screen.
  def self.battle_fields
    fields = {} of String => String
    %w[actor skill peace round banner boss.name mood boss.count].each { |key| fields[key] = "text" }
    %w[peace.ready boss.present].each { |key| fields[key] = "boolean" }
    %w[resistance resistance.max].each { |key| fields[key] = "number" }
    4.times { |index| fields["shield.#{index}"] = "boolean" }
    6.times do |index|
      fields["turn.#{index}"] = "texture"
      fields["turn.#{index}.linked"] = "boolean"
      fields["turn.#{index}.present"] = "boolean"
    end
    PARTY_IDS.each do |id|
      fields["#{id}.name"] = "text"
      fields["#{id}.active"] = fields["#{id}.present"] = "boolean"
      %w[hp cp].each do |stat|
        fields["#{id}.#{stat}"] = fields["#{id}.#{stat}.max"] = "number"
        fields["#{id}.#{stat}.text"] = "text"
      end
    end
    fields
  end

  BATTLE_MODEL = Garnet::UI::Declarative::ModelSchema.register(
    "tideweave.battle", battle_fields, Encounter::ActionKind.values.map(&.to_s),
    scenarios: {
      "Low health" => {
        "nerea.active" => "true", "koa.active" => "false", "nerea.hp" => "9", "nerea.hp.max" => "88",
        "nerea.hp.text" => "9", "actor" => "NEREA", "banner" => "Nerea needs help!",
      },
      "Peace offer" => {
        "resistance" => "0", "resistance.max" => "100", "boss.count" => "0/100",
        "shield.0" => "false", "shield.1" => "false", "shield.2" => "false", "shield.3" => "false",
        "peace.ready" => "true", "peace" => "4  Offer Peace", "mood" => "Sympathetic",
        "banner" => "The Reef-Snapper is ready to listen.",
      },
    })
end
