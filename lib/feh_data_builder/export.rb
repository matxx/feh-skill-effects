# frozen_string_literal: true

module FehDataBuilder
  # Build the entries of `skill-effects.json`, one per skill that has a description, then the captain skills:
  # - `id`: the internal id of the skill (`SID_...`, or `CAPTAIN_...`);
  # - `description`: the in-game text (`USEN/Message/Data`, key `MSID_H_...`). As in the game, a weapon refined for an
  #   effect has its own text, then the one of the effect, which is in another record (`refine_id`);
  # - `effects`: the parsed sentences, with `text` nodes where the text is not understood yet;
  # - `simplified`: the effects rendered as a short bullet list with `{icon}` placeholders;
  # - `check`: how many numbers of `effects` the skill record confirms (see `Description::Check`).
  class Export
    def initialize(assets = Assets.new)
      @assets = assets
    end

    def data = skills + CaptainSkills.new(@assets).effects

    # without the captain skills
    def skills
      records.filter_map do |skill|
        texts = texts(skill)
        entry(skill, texts) if texts.any?
      end
    end

    # the ids of the skills with an empty description: they have no effect (a missing one says nothing about them)
    def plain
      empty = records.select { |skill| messages.fetch(skill['desc_id'], '').nil? && texts(skill).empty? }
      empty.map { |skill| skill['id_tag'] }
    end

    private

    def records = @assets.skills
    def messages = @messages ||= @assets.messages
    def by_id = @by_id ||= records.to_h { |skill| [skill['id_tag'], skill] }

    # what the refine adds to a weapon
    def added(skill) = by_id[skill['refine_id']]
    def texts(skill) = [skill, added(skill)].compact.filter_map { |record| messages[record['desc_id']] }

    def entry(skill, texts)
      parsed = effects(texts)
      { 'id' => skill['id_tag'], 'description' => texts.join("\n\n"), 'effects' => parsed,
        'simplified' => Description::Renderer.render(parsed),
        'check' => Description::Check.call(parsed, skill, by_id[skill['refine_base']], added(skill)), }
    end

    # each text is read alone: nothing in one refers to the other
    def effects(texts)
      all = texts.map { |text| parsed[text] }
      return all.first if all.one?

      { 'body' => all.flat_map { |one| one['body'] }, 'glossary' => all.map { |one| one['glossary'] }.reduce(:merge) }
    end

    def parsed = @parsed ||= Hash.new { |hash, text| hash[text] = Description.parse(text) }
  end
end
