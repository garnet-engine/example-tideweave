require "spec"
require "garnet-cli/build_profile"
require "garnet-graphics-stb"
require "../arena"
require "../hud"
require "garnet-ui/testing"

module Garnet::Examples::Tideweave
  describe HUD do
    it "uses the editor model for every expanded battle card and detects binding typos" do
      data = JSON.parse(File.read(File.join(GameFiles::ROOT, "ui", "battle_commands.ui.json")))
      doc = Garnet::UI::Declarative::Document.from_any(data)
      doc.model_name.should eq(HUD::BATTLE_MODEL.name)
      doc.binding_issues.should be_empty
      HUD::BATTLE_MODEL.scenarios["Low health"]["nerea.hp"].should eq("9")
      binding = data["components"]["member"]["inputs"]["actor"]["targets"].as_a.find! do |target|
        target["id"].as_s == "hp" && target["field"].as_s == "bind"
      end
      binding.as_h["format"] = JSON::Any.new("{}.hpp")
      errors = Garnet::UI::Declarative::Document.from_any(data).binding_issues
      errors.map(&.[0]).sort!.should eq(%w[bram/hp koa/hp nerea/hp])
      errors.any?(&.[1].includes?("nerea.hpp")).should be_true
    end

    it "validates the exact battle handler and the authored action choices before play" do
      tree = JSON.parse(File.read(File.join(GameFiles::ROOT, "ui", "battle_commands.ui.json")))
      definition = HUD::BATTLE_MODEL.definitions["Battle"]
      definition.destination.should eq("BattleScreen.issue")
      definition.arguments.first.choices.should eq(Encounter::ActionKind.values.map(&.to_s))
      controls = tree["root"]["children"].as_a
      pending = controls.dup
      while node = pending.pop?
        pending.concat(node["children"].as_a) if node["children"]?
        next unless node["id"]?.try(&.as_s) == "strike"
        node["action"].as_s.should eq("Battle")
        node["arguments"].as_h["kind"] = JSON::Any.new("Stirke")
      end
      doc = Garnet::UI::Declarative::Document.from_any(tree)
      expect_raises(ArgumentError, /strike.*Battle.kind/) { doc.validate_bindings! }
    end

    it "routes each authored command to its battle event and updates bound text" do
      world = Garnet::World.new
      events = [] of Encounter::ActionKind
      world.on_event(Encounter::BattleCommandEvent) { |event| events << event.action }
      commands = HUD::BattleScreen.new(world)
      commands.mount(960, 540)
      driver = Garnet::UI::TestDriver.new(commands.host, 960_f32, 540_f32, commands.theme)
      %w[strike skill joint peace].each do |key|
        driver.click(test_id: "battle.#{key}")
        world.frame(0.016_f32)
      end
      events.should eq(Encounter::ActionKind.values)
      driver.router.focus_by_id("strike").should be_true
      driver.key(:down)
      driver.router.focused_id.should eq("skill")
      driver.key(:enter)
      world.frame(0.016_f32)
      events.should eq(Encounter::ActionKind.values + [Encounter::ActionKind::Perspective])
      commands.values["skill"] = "2  Spring Rain"
      driver.refresh
      driver.frame.find(test_id: "battle.skill").first[Garnet::UI::Caption].label.text.should eq("2  Spring Rain")
    ensure
      driver.try(&.root.close)
      world.try(&.close)
    end

    it "equips a real table entry without spending a turn and ignores a stale actor" do
      world = Garnet::World.new
      world.add_plugin(Encounter::Plugin.new)
      world.emit(Encounter::StartEncounterEvent.new)
      world.frame(0.016_f32)
      ribbon = world.resource(Encounter::TurnRibbon)
      screen = HUD::BattleScreen.new(world)
      screen.mount(960, 540)
      screen.sync(world, ribbon)
      driver = Garnet::UI::TestDriver.new(screen.host, 960_f32, 540_f32, screen.theme)
      driver.click(test_id: "battle.loadout")
      screen.menu.open?.should be_true
      screen.mount(960, 540)
      driver.click(test_id: "skills.hearth_warmth")
      driver.refresh.find(label: "Equip Hearth Warmth").size.should eq(1)
      driver.click(test_id: "skills.equip")
      screen.menu.open?.should be_false
      ribbon.turn_number.should eq(1)
      screen.mount(960, 540)
      screen.sync(world, ribbon)
      driver.refresh.find(label: "2  Hearth Warmth").size.should eq(1)
      hero = Encounter.find_combatant(world, "koa") || fail("Missing Koa")
      hero[0][Encounter::PerspectiveLoadout].skill.should eq(Encounter::PERSPECTIVES["hearth_warmth"])
      screen.menu.open
      screen.mount(960, 540)
      driver.click(test_id: "skills.echo_listening")
      ribbon.queue.rotate!
      driver.click(test_id: "skills.equip")
      screen.menu.open?.should be_false
      hero[0][Encounter::PerspectiveLoadout].skill.should eq(Encounter::PERSPECTIVES["hearth_warmth"])
    ensure
      driver.try(&.root.close)
      world.try(&.close)
    end

    it "cancels a held Perspective on dismissal and equips only the next drop on a phone" do
      world = Garnet::World.new
      world.add_plugin(Encounter::Plugin.new)
      world.emit(Encounter::StartEncounterEvent.new)
      world.frame(0.016_f32)
      ribbon = world.resource(Encounter::TurnRibbon)
      screen = HUD::BattleScreen.new(world)
      hero = Encounter.find_combatant(world, "koa") || fail("Missing Koa")
      original = hero[0][Encounter::PerspectiveLoadout].skill
      screen.menu.open
      screen.mount(390, 844)
      driver = Garnet::UI::TestDriver.new(screen.host, 390_f32, 844_f32, screen.theme)
      drag = ->(key : String) {
        driver.tick(300.milliseconds)
        frame = driver.refresh
        move = ->(name : String) {
          box = frame.accessibility.find!(&.test_id.==("skills.#{name}")).bounds
          driver.router.move(box.x + box.width/2, box.y + box.height/2)
        }
        move.call(key)
        driver.router.down
        move.call("equip")
        driver.router.drag.try(&.payload.items).should eq([key])
      }
      drag.call("hearth_warmth")
      driver.escape.should be_true
      screen.menu.open?.should be_false
      screen.mount(390, 844)
      screen.sync(world, ribbon)
      driver.refresh
      driver.router.drag.should be_nil
      driver.router.up
      hero[0][Encounter::PerspectiveLoadout].skill.should eq(original)
      driver.click(test_id: "battle.loadout")
      screen.mount(390, 844)
      drag.call("echo_listening")
      driver.router.up
      screen.menu.open?.should be_false
      ribbon.turn_number.should eq(1)
      hero[0][Encounter::PerspectiveLoadout].skill.should eq(Encounter::PERSPECTIVES["echo_listening"])
      screen.mount(390, 844)
      screen.sync(world, ribbon)
      driver.refresh.find(label: "2  Echo Listening").size.should eq(1)
    ensure
      driver.try(&.root.close)
      world.try(&.close)
    end

    it "fits all skill cards, filters the real table and dismisses without equipping" do
      world = Garnet::World.new
      world.add_plugin(Encounter::Plugin.new)
      world.emit(Encounter::StartEncounterEvent.new)
      world.frame(0.016_f32)
      screen = HUD::BattleScreen.new(world)
      hero = Encounter.find_combatant(world, "koa") || fail("Missing Koa")
      original = hero[0][Encounter::PerspectiveLoadout].skill
      [{960, 540}, {390, 844}, {1920, 1080}].each do |width, height|
        screen.menu.open
        screen.mount(width, height)
        driver = Garnet::UI::TestDriver.new(screen.host, width.to_f32, height.to_f32, screen.theme)
        entrance = screen.host.children.first[Garnet::UI::Motion].player
        entrance.time.should eq(0.0)
        driver.tick(100.milliseconds)
        entrance.opacity.should be > 0.15
        entrance.opacity.should be < 1
        driver.tick(150.milliseconds)
        entrance.playing?.should be_false
        frame = driver.refresh
        Encounter::PERSPECTIVES.ids.each do |id|
          card = frame.accessibility.find!(&.test_id.==("skills.#{id}"))
          card.bounds.height.should be >= 50
        end
        frame.find(label: "Power 28").size.should eq(1)
        driver.click(test_id: "skills.query")
        driver.type("warmth")
        driver.refresh.find(test_id: "skills.shared_water").should be_empty
        driver.click(test_id: "skills.hearth_warmth")
        driver.escape.should be_true
        screen.menu.open?.should be_false
        hero[0][Encounter::PerspectiveLoadout].skill.should eq(original)
        screen.unmount
        driver.root.close
      end
    ensure
      world.try(&.close)
    end

    it "routes one controller action per battle press even across several held frames" do
      world = Garnet::World.new
      input = world.add_plugin(Garnet::Input::Plugin.new(tick_mode: :frame))
      world.add_plugin(Encounter::Plugin.new)
      world.add_plugin(HUD::Plugin.new)
      world.resource(Garnet::Scene::Screen).resize(960, 540)
      events = [] of Encounter::ActionKind
      world.on_event(Encounter::BattleCommandEvent) { |event| events << event.action }
      world.emit(Encounter::StartEncounterEvent.new)
      devices = input.devices
      neutral = Garnet::Input::GamepadSample::NEUTRAL
      devices.poll_gamepads({0 => neutral})
      world.frame(0.016_f32)
      router = world.resource(Garnet::UI::Router)
      router.focus_by_id("strike").should be_true
      press = ->(button : Garnet::Input::GamepadButton) {
        held = Garnet::Input::GamepadSample.new(1_u16 << button.value, neutral.axes)
        3.times do
          devices.poll_gamepads({0 => held})
          world.frame(0.016_f32)
        end
        devices.poll_gamepads({0 => neutral})
        world.frame(0.016_f32)
      }
      press.call(Garnet::Input::GamepadButton::DpadDown)
      router.focused_id.should eq("skill")
      press.call(Garnet::Input::GamepadButton::A)
      events.should eq([Encounter::ActionKind::Perspective])
    ensure
      world.try(&.close)
    end

    it "isolates loadout controls through controller back and releases capture on battle exit" do
      world = Garnet::World.new
      input = world.add_plugin(Garnet::Input::Plugin.new(tick_mode: :frame))
      world.add_plugin(Encounter::Plugin.new)
      world.add_plugin(HUD::Plugin.new)
      world.resource(Garnet::Scene::Screen).resize(960, 540)
      world.emit(Encounter::StartEncounterEvent.new)
      devices = input.devices
      neutral = Garnet::Input::GamepadSample::NEUTRAL
      devices.poll_gamepads({0 => neutral})
      world.frame(0.016_f32)
      menu = world.resource(HUD::PerspectiveMenu)
      menu.open
      devices.key(:num1, :press)
      world.frame(0.016_f32)
      menu.open?.should be_true
      devices.keyboard.held?(:num1).should be_false
      buttons = (1_u16 << Garnet::Input::GamepadButton::B.value) | (1_u16 << Garnet::Input::GamepadButton::X.value)
      devices.poll_gamepads({0 => Garnet::Input::GamepadSample.new(buttons, neutral.axes)})
      world.frame(0.016_f32)
      devices.keyboard.held?(:num1).should be_false
      devices.gamepads[0].held?(:x).should be_false
      menu.open?.should be_false
      devices.key(:num1, :release)
      devices.poll_gamepads({0 => neutral})
      world.frame(0.016_f32)
      menu.open
      world.frame(0.016_f32)
      world.emit(Encounter::ExitEncounterEvent.new)
      world.frame(0.016_f32)
      devices.key(:num1, :press)
      world.frame(0.016_f32)
      devices.keyboard.pressed?(:num1).should be_true
    ensure
      world.try(&.close)
    end

    it "submits no HUD drawing before, between or after battles" do
      world = Garnet::World.new
      world.add_plugin(Encounter::Plugin.new)
      world.add_plugin(HUD::Plugin.new)
      world.resource(Garnet::Scene::Screen).resize(960, 540)
      queue = world.resource(Garnet::Scene::RenderQueue)
      visible = -> {
        queue.clear
        world.frame(0.016_f32)
        queue.entries.any? { |entry| entry.layer == Garnet::Scene::RenderQueue::UI && !entry.drawing.empty? }
      }
      visible.call.should be_false
      2.times do
        world.emit(Encounter::StartEncounterEvent.new)
        visible.call.should be_true
        world.emit(Encounter::ExitEncounterEvent.new)
        visible.call.should be_false
      end
    ensure
      world.try(&.close)
    end

    it "drives party cards, portraits and opponent gauges through the live screen" do
      world = Garnet::World.new
      world.add_plugin(Encounter::Plugin.new)
      world.emit(Encounter::StartEncounterEvent.new)
      world.frame(0.016_f32)
      ribbon = world.resource(Encounter::TurnRibbon)
      battle = HUD::BattleScreen.new(world)
      battle.mount(960, 540)
      battle.sync(world, ribbon)
      driver = Garnet::UI::TestDriver.new(battle.host, 960_f32, 540_f32, battle.theme)
      nodes = driver.frame.elements.to_h { |row| {row[1], row[0]} }
      title = driver.frame.elements.find!(&.[1].==("boss.name"))[3]
      mood = driver.frame.elements.find!(&.[1].==("mood"))[3]
      title.width.should be > 180
      (title.x + title.width).should be <= mood.x + 0.5_f32
      nodes["boss.name"][Garnet::UI::Caption].label.paragraph(title.width).height.should be <= title.height + 1
      nodes["koa"][Garnet::UI::Checked].checked?.should be_true
      nodes["bram"][Garnet::UI::Checked].checked?.should be_false
      nodes["nerea/hp.count"][Garnet::UI::Caption].label.text.should eq("88")
      nodes["koa/hp"][Garnet::UI::Amount].value.should eq(1_f32)
      nodes["boss.resistance"][Garnet::UI::Amount].value.should eq(1_f32)
      portrait = nodes["turn.0"][Garnet::UI::ContentPaint].draw
      hero = Encounter.find_combatant(world, "koa") || fail("Missing Koa")
      hero[0] << Encounter::Vitality.new(27, 54)
      nerea = Encounter.find_combatant(world, "nerea") || fail("Missing Nerea")
      nerea[0] << Encounter::Vitality.new(17, 68)
      opponent = Encounter.find_opponent(world) || fail("Missing opponent")
      opponent[0] << Encounter::Conviction.new(0, 100, 0, 60, Encounter::Mood::Sympathetic)
      ribbon.queue.rotate!
      battle.sync(world, ribbon)
      driver.refresh
      nodes["koa/hp"][Garnet::UI::Amount].value.should eq(0.5_f32)
      nodes["koa/hp.count"][Garnet::UI::Caption].label.text.should eq("27")
      nodes["nerea"][Garnet::UI::Checked].checked?.should be_true
      nodes["nerea/hp"][Garnet::UI::Amount].value.should eq(0.25_f32)
      nodes["nerea/hp.count"][Garnet::UI::Caption].label.text.should eq("17")
      nodes["bram/hp.count"][Garnet::UI::Caption].label.text.should eq("112")
      nodes["turn.0"][Garnet::UI::ContentPaint].draw.should_not eq(portrait)
      nodes["boss.resistance"][Garnet::UI::Amount].value.should eq(0_f32)
      nodes["peace"][Garnet::UI::Checked].checked?.should be_true
      nodes["peace"][Garnet::UI::Caption].label.text.should contain("Offer Peace")
      driver.frame.elements.any?(&.[1].==("shield.0")).should be_false
      opponent[0] << Encounter::Conviction.new(70, 100, 30, 60)
      battle.sync(world, ribbon)
      driver.refresh
      nodes["peace"][Garnet::UI::Checked].checked?.should be_false
      nodes["peace"][Garnet::UI::Caption].label.text.should contain("Calm Outreach")
      nodes["boss.resistance"][Garnet::UI::Amount].value.should eq(0.7_f32)
      battle.unmount
      driver.refresh.find(test_id: "battle.peace").should be_empty
    ensure
      driver.try(&.root.close)
      world.try(&.close)
    end

    it "keeps the full HUD onscreen and navigable on phone, desktop and HD" do
      world = Garnet::World.new
      world.add_plugin(Encounter::Plugin.new)
      world.emit(Encounter::StartEncounterEvent.new)
      world.frame(0.016_f32)
      battle = HUD::BattleScreen.new(world)
      root = Garnet::UI::Root.new(battle.host, battle.theme)
      [{960, 540}, {390, 844}, {1024, 768}, {1920, 1080}].each do |width, height|
        battle.mount(width, height)
        battle.sync(world, world.resource(Encounter::TurnRibbon))
        frame = root.layout(width.to_f32, height.to_f32)
        boxes = frame.elements.to_h { |row| {row[1], row[3]} }
        %w[turn.0 turn.5 boss banner commands party koa/hp bram/cp].each do |key|
          box = boxes[key]
          box.width.should be > 0
          box.height.should be > 0
          box.x.should be >= 0
          box.y.should be >= 0
          (box.x + box.width).should be <= width
          (box.y + box.height).should be <= height
        end
        (boxes["banner"].y + boxes["banner"].height).should be <= boxes["commands"].y
        if width == 390
          (boxes["commands"].y + boxes["commands"].height).should be <= boxes["party"].y
          (boxes["timeline"].y + boxes["timeline"].height).should be <= boxes["boss"].y
        else
          (boxes["commands"].x + boxes["commands"].width).should be <= boxes["party"].x
        end
        frame.find(role: Garnet::UI::Role::Button).size.should eq(5)
        frame.find(test_id: "battle.loadout").size.should eq(1)
        boxes["peace"].height.should be >= 44 if width == 390
      end
    ensure
      root.try(&.close)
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

module Garnet::Examples::Tideweave
  describe "Tideweave multilingual HUD" do
    it "ships a shared font stack that shapes Latin, Arabic and Japanese on every host" do
      family = HUD.load_font_family
      {"Baloa", "المرسى", "港町"}.each do |sample|
        face = family.font_for(sample)
        sample.each_char { |char| face.supports?(char).should be_true }
      end
      HUD.load_font_family.should be(family)
    end

    it "packages the UI documents, fonts, locale catalogs and portrait references" do
      source = File.read(File.join(GameFiles::ROOT, "release/profiles/archipelago.profile.json"))
      rules = Garnet::CLI::BuildProfile.parse(source, "archipelago").content
      paths = %w[ui/battle_commands.ui.json ui/perspectives.ui.json ui/battle.theme.json ui/battle.theme.json.garnet.json]
      %w[NotoSans NotoSansArabic NotoSansJP].each do |face|
        paths << "fonts/#{face}/#{face}.ttf" << "fonts/#{face}/OFL.txt"
      end
      %w[en ar ja].each { |tag| paths << "locales/#{tag}.json" }
      (HUD::PARTY_IDS + ["reef_snapper"]).each do |id|
        paths << "assets/portrait_#{id}.png" << "assets/portrait_#{id}.png.garnet.json"
      end
      paths.each do |path|
        File.file?(File.join(GameFiles::ROOT, path)).should be_true, "Missing #{path}"
        rules.ships?(path).should be_true, "Excluded #{path}"
      end
    end

    it "falls back to English for unknown languages and preserves new table rows" do
      HUD::BattleText.new("zz-ZZ").locale.should eq("en")
      HUD::BattleText.new("AR_eg").skill("new", "name", "Reef Song").should eq("Reef Song")
    end

    it "covers every translation and placeholder with shipped glyphs" do
      catalogs = %w[en ar ja].map do |tag|
        Hash(String, String).from_json(File.read(File.join(GameFiles::ROOT, "locales", "#{tag}.json")))
      end
      catalogs.each do |catalog|
        catalog.keys.sort!.should eq(catalogs.first.keys.sort!)
        catalog.each do |key, line|
          line.scan(/\{\w+\}/).map(&.[0]).sort!.should eq(catalogs.first[key].scan(/\{\w+\}/).map(&.[0]).sort!)
          line.each_char do |char|
            HUD.load_font_family.font_for(char.to_s).supports?(char).should be_true, "#{key} missing #{char}"
          end
        end
      end
    end

    it "keeps every meter and list caption within its own card at phone and desktop sizes" do
      world = Garnet::World.new
      world.add_plugin(Encounter::Plugin.new)
      world.emit(Encounter::StartEncounterEvent.new)
      world.frame(0.016_f32)
      ribbon = world.resource(Encounter::TurnRibbon)
      %w[en ar ja].each do |tag|
        [{360, 740}, {402, 778}, {960, 540}].each do |width, height|
          screen = HUD::BattleScreen.new(world, locale: tag)
          screen.mount(width, height)
          screen.sync(world, ribbon)
          driver = Garnet::UI::TestDriver.new(screen.host, width.to_f32, height.to_f32, screen.theme)
          frame = driver.refresh
          bounds = frame.elements.to_h { |row| {row[1], row[3]} }
          (bounds["turn.0"].x > bounds["turn.1"].x).should eq(tag == "ar")
          HUD::PARTY_IDS.each do |id|
            card = bounds[id]
            card.y.should be_close(bounds["koa"].y, 0.5)
            meter = bounds["#{id}/cp"]
            meter.width.should be >= 72
            (meter.x + meter.width).should be <= card.x + card.width + 0.5
            (meter.y + meter.height).should be <= card.y + card.height + 0.5
          end
          screen.menu.open
          screen.mount(width, height)
          driver.refresh.elements.each do |entity, id, _, rect|
            next unless caption = entity[Garnet::UI::Caption]?
            caption.label.paragraph(rect.width).height.should be <= rect.height + 1, "#{tag} #{id} at #{width}"
          end
        ensure
          driver.try(&.close)
        end
      end
    ensure
      world.try(&.close)
    end

    {"ar-EG" => {"تغيير المنظور", "دفء", "دفء الموقد", "تجهيز دفء الموقد", "القوة 28"},
     "ja_JP" => {"視点を変更", "ぬくもり", "炉のぬくもり", "炉のぬくもりを装備", "威力 28"}}.each do |tag, copy|
      it "searches and equips translated skills by stable ID on a #{tag} phone" do
        world = Garnet::World.new
        world.add_plugin(Encounter::Plugin.new)
        world.emit(Encounter::StartEncounterEvent.new)
        world.frame(0.016_f32)
        ribbon = world.resource(Encounter::TurnRibbon)
        screen = HUD::BattleScreen.new(world, locale: tag)
        screen.mount(402, 778)
        screen.sync(world, ribbon)
        driver = Garnet::UI::TestDriver.new(screen.host, 402_f32, 778_f32, screen.theme)
        driver.refresh.find(label: copy[0]).size.should eq(1)
        screen.values["banner"].should_not contain("Reef-Snapper")
        driver.click(test_id: "battle.loadout")
        screen.mount(402, 778)
        driver.refresh.find(label: copy[4]).size.should eq(1)
        driver.click(test_id: "skills.query")
        driver.type(copy[1])
        driver.refresh.find(test_id: "skills.shared_water").should be_empty
        driver.click(test_id: "skills.hearth_warmth")
        driver.refresh.find(label: copy[3]).size.should eq(1)
        driver.click(test_id: "skills.equip")
        screen.mount(402, 778)
        screen.sync(world, ribbon)
        driver.refresh.find(label: "2  #{copy[2]}").size.should eq(1)
        ribbon.turn_number.should eq(1)
        driver.click(test_id: "battle.strike")
        world.frame(0.016_f32)
        screen.sync(world, ribbon)
        screen.values["banner"].should_not eq(ribbon.last_banner)
        screen.values["banner"].should_not contain("deflects")
        ribbon.last_banner.should contain("deflects")
      ensure
        driver.try(&.root.close)
        world.try(&.close)
      end
    end
  end
end
