require "./interface_text"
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
    "tideweave.battle", battle_fields,
    definitions: {
      "Battle" => Garnet::UI::Declarative::CommandDefinition.new("BattleScreen.issue", [
        Garnet::UI::Declarative::WidgetProperty.choice("kind", "Strike", Encounter::ActionKind.values.map(&.to_s), label: "Battle action"),
      ]),
      "Loadout" => Garnet::UI::Declarative::CommandDefinition.new("PerspectiveMenu.open"),
    },
    scenarios: {
      "Low health" => {
        "nerea.active" => "true", "koa.active" => "false", "nerea.hp" => "9", "nerea.hp.max" => "88",
        "nerea.hp.text" => "9", "actor" => "NEREA  ·  PRISM-KEEPER", "skill" => "2  Echo Listening",
        "banner" => "Nerea needs help!",
      },
      "Peace offer" => {
        "resistance" => "0", "resistance.max" => "100", "boss.count" => "STAGGERED",
        "shield.0" => "false", "shield.1" => "false", "shield.2" => "false", "shield.3" => "false",
        "peace.ready" => "true", "peace" => "4  Offer Peace!", "mood" => "SYMPATHETIC",
        "banner" => "The Reef-Snapper is ready to listen.",
      },
    })
end

module Garnet::Examples::Tideweave::HUD
  def self.perspective_catalog
    rows = [] of Garnet::UI::Declarative::Item
    Encounter::PERSPECTIVES.each_with_id do |skill, id|
      rows << Garnet::UI::Declarative::Item.new(id, {
        "name" => skill.name, "origin" => skill.origin, "power" => skill.resistance_power.to_s,
        "description" => skill.description, "restore" => skill.composure_restore.to_s,
      })
    end
    Garnet::UI::Declarative::CollectionSchema.new({
      "name" => "text", "origin" => "text", "description" => "text", "power" => "number", "restore" => "number",
    }, rows)
  end

  LOADOUT_MODEL = Garnet::UI::Declarative::ModelSchema.register(
    "tideweave.loadout", {"query" => "text", "detail" => "text", "title" => "text", "equip" => "text"},
    %w[Inspect Equip Close], collections: {"skills" => perspective_catalog},
    scenarios: {"Search" => {"query" => "Water"}, "Large inventory" => {"skills" => "1000"},
                "Loading" => {"skills" => "loading"}, "Offline" => {"skills" => "error"}})
end

# Crystal skips unused constants when the editor only requires this file.
# Force both registrations without constructing a HUD or a game world.
Garnet::Examples::Tideweave::HUD::BATTLE_MODEL
Garnet::Examples::Tideweave::HUD::LOADOUT_MODEL
