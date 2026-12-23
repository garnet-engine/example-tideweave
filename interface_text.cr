require "garnet-ui"
require "garnet-scene-data/ui_messages"
require "garnet-text-harfbuzz"
require "./game_files"

module Garnet::Examples::Tideweave::HUD
  # Use identical faces in the editor, battle, navigation and combat popups.
  FONTS = Garnet::Text::FontFamily.new(%w[NotoSans NotoSansArabic NotoSansJP].map do |face|
    path = File.join(GameFiles::ROOT, "fonts", face, "#{face}.ttf")
    Garnet::Text::HarfBuzzFont.new(Garnet::Content::FileSource.new(path)).as(Garnet::Text::Font)
  end)

  def self.load_font_family : Garnet::Text::FontFamily
    FONTS
  end

  # Locale is fixed for the lifetime of a screen, including remounts.
  class BattleText
    MESSAGES = Garnet::Localization::Messages.from_directory("en", File.join(GameFiles::ROOT, "locales"))
    WIDGETS  = Garnet::SceneData::UIMessages.new(MESSAGES)
    getter locale : String

    def initialize(tag : String = ENV["TIDEWEAVE_LOCALE"]? || "en")
      language = tag.downcase.tr("_", "-").partition('-').first
      @locale = MESSAGES.locales.includes?(language) ? language : "en"
    end

    def text(key, arguments = {} of String => String)
      MESSAGES.format(@locale, key, arguments)
    end

    # Keep newly authored data usable until a translation is available.
    def translated(key, original)
      @locale == "en" ? original : text(key)
    rescue KeyError
      original
    end

    def skill(id, field, fallback)
      translated("tideweave.loadout.skills.#{id}.#{field}", fallback)
    end

    def localize(node, model)
      WIDGETS.translate_tree(node, model, @locale) unless @locale == "en"
    end
  end
end

Garnet::UI::Declarative::FontLibrary.register("Tideweave", Garnet::Examples::Tideweave::HUD.load_font_family)
