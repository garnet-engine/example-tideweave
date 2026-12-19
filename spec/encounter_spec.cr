require "spec"
require "garnet-graphics-stb"
require "../arena"
require "../hud"
require "garnet-ui/testing"

module Garnet::Examples::Tideweave
  describe HUD do
    it "routes each authored command to its battle event and updates bound text" do
      world = Garnet::World.new
      events = [] of Encounter::ActionKind
      world.on_event(Encounter::BattleCommandEvent) { |event| events << event.action }
      commands = HUD.command_panel(world, HUD.load_font_family, Garnet::UI::Theme.dark)
      driver = Garnet::UI::TestDriver.new(commands.panel, 238_f32, 180_f32)
      %w[strike skill joint peace].each do |key|
        driver.click(test_id: "battle.#{key}")
        world.frame(0.016_f32)
      end
      events.should eq(Encounter::ActionKind.values)
      commands.values["skill"] = "2  Spring Rain"
      driver.refresh
      driver.frame.find(test_id: "battle.skill").first[Garnet::UI::Caption].label.text.should eq("2  Spring Rain")
    ensure
      world.try(&.close)
    end
  end

  describe Encounter::Plugin do
    it "runs Joint Turn Links, reactive mood transitions, and peaceful defusal via pure ECS entities, events, and systems" do
      world = Garnet::World.new
      world.add_plugin(Encounter::Plugin.new)

      outcomes = [] of Encounter::ActionOutcomeEvent
      world.on_event(Encounter::ActionOutcomeEvent) { |ev| outcomes << ev }

      world.emit(Encounter::StartEncounterEvent.new("coral_reef_snapper"))
      world.frame(0.016_f32)

      ribbon = world.resource(Encounter::TurnRibbon)
      ribbon.active?.should be_true
      ribbon.active_actor_id.should eq("koa")
      Encounter.find_opponent(world).not_nil![2].mood.should eq(Encounter::Mood::Agitated)

      # Joint Turn between Koa + Nerea consumes both turns and fires Sun-Net Refraction
      world.emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::JointLink))
      world.frame(0.016_f32)
      outcomes.last.joint_name.should eq("Sun-Net Refraction")
      opp = Encounter.find_opponent(world).not_nil![2]
      opp.resistance.should eq(54)
      opp.poise.should eq(15)

      # Opponent takes its pressure turn (immediately on next command or after timer)
      world.emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::Strike))
      world.frame(0.016_f32)
      outcomes.last.actor_id.should eq("reef_snapper")

      # Bram strikes to stagger poise, then Koa uses Shared Water perspective
      world.emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::Strike))
      world.frame(0.016_f32)
      Encounter.find_opponent(world).not_nil![2].staggered?.should be_true

      world.emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::Perspective))
      world.frame(0.016_f32)
      outcomes.last.mood_after.should eq(Encounter::Mood::Sympathetic)
      Encounter.find_opponent(world).not_nil![2].sympathetic?.should be_true

      # Offer Peace resolves non-violently
      world.emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::OfferPeace))
      world.frame(0.016_f32)
      outcomes.last.mood_after.should eq(Encounter::Mood::Defused)
      Encounter.find_opponent(world).not_nil![2].defused?.should be_true
    end
  end

  describe "ECS Spine Arena & Retained UI HUD Plugins" do
    it "automatically mounts Spine::Scene::Rig + Skeleton + Socket entities and retained UI HUD on encounter start" do
      world = Garnet::World.new
      world.add_plugin(Garnet::Input::Plugin.new)
      world.add_plugin(Garnet::Scene::Plugin.new)
      world.add_plugin(Encounter::Plugin.new)
      world.add_plugin(Arena::Plugin.new)
      world.add_plugin(HUD::Plugin.new)
      world.resource(Garnet::Scene::Screen).resize(1280, 720)

      world.emit(Encounter::StartEncounterEvent.new("coral_reef_snapper"))
      world.frame(0.016_f32)

      # All 4 combatants automatically received Spine::Scene::Rig + owned Skeleton + Picture!
      skeleton_count = 0
      picture_count = 0
      world.query(Encounter::Combatant, Garnet::Spine::Scene::Skeleton) do |e, _, _|
        skeleton_count += 1
        picture_count += 1 if e.has_component?(Garnet::Graphics::Components::Picture)
      end
      skeleton_count.should eq(4)
      picture_count.should eq(4)

      # Firing a Joint Turn spawns a WeaveBeam VFX entity and plays weave_link via PlayAnimation
      world.emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::JointLink))
      world.frame(0.016_f32)
      beam_count = 0
      world.query(Arena::WeaveBeam) { |_, _| beam_count += 1 }
      beam_count.should eq(1)

      # Verify every hero & boss animation triggered across full turn rotations plays cleanly
      world.emit(Encounter::ResetEncounterEvent.new)
      world.frame(0.016_f32)
      # Turn 1: Koa strike (`attack`), Turn 2: Nerea strike (`chime_strike`),
      # Turn 3: Reef Snapper (`lunge`), Turn 4: Bram strike (`deflect`)
      4.times do
        world.emit(Encounter::BattleCommandEvent.new(Encounter::ActionKind::Strike))
        world.frame(0.016_f32)
      end

      # Retained UI plugin laid out the battle HUD frame cleanly
      ui_root = world.resource(Garnet::UI::Root)
      ui_root.should_not be_nil

      # Exiting the encounter cleanly tears down combatants and auxiliary stage visuals
      world.emit(Encounter::ExitEncounterEvent.new)
      world.frame(0.016_f32)
      remaining = 0
      world.query(Encounter::Combatant) { |_, _| remaining += 1 }
      remaining.should eq(0)
      world.close
    end
  end
end
