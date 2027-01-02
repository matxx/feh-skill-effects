# frozen_string_literal: true

module FehDataBuilder
  module Description
    # The notes which change what an effect does, as data: `{ 'type' => 'excluding_aoe', 'text' => <as written> }`.
    # The other parts of the same note stay together: `max 15` is about the `X = ...` next to it. The `text` is only
    # there for display.
    module NoteTypes
      SEPARATOR = /; |\. (?=[A-Z])/
      # a note can start a sentence: the case is ignored
      TYPES = {
        'excluding_aoe' => /excluding area-of-effect Specials/,
        'excluding_ranged_cavalry' => /(?:excluding|no effect on) cavalry allies with Range = 2/,
        'even_if_defeated' => /(?:(?:HP restored|bonus granted) to allies|granted) even if unit's HP reaches 0/,
        # judged where the units are once the movements after the combat are over
        'after_movements' => [
          /If a skill that moves unit after combat is used, references unit's position after that movement occurs/,
          /if a skill effect moves unit after combat, this effect occurs based on unit's final placement after that movement/,
          /"within \d spaces" is calculated based on the position (?:of unit )?after triggering post-combat skill effects that change positioning/,
        ],
        'not_if_defeated_without_special' =>
          /this effect does not trigger if unit has not triggered Special and unit is defeated during combat/,
        'not_while_style_restricted' =>
          /does not trigger while restrictions on use of Style remain due to the effects of .+ Style, excluding immediately after using .+ Style/,
        'other_canto' => /can be triggered by any Canto effect other than the Canto effect from this Special/,
        'used_without_follow_up' =>
          /this effect is counted as having triggered even if foe does not perform a follow-up attack during combat/,
        # used up with the others, even with less HP than its own condition tells
        'used_up_despite_hp' =>
          /when any other such effect triggers, this effect will trigger too, regardless of its HP conditional/,
        'non_special' => /considered a non-Special effect/,
        'no_stack_precombat_damage' => /does not stack with other "deals X damage as combat begins" effects/,
        'only_if_can_attack' => /activates only when unit can attack in combat/,
        'after_special_combat' => /activates after combat where Special is triggered/,
      }.transform_values { |patterns| /\A(?:#{Array(patterns).map(&:source).join('|')})\.?\z/i }.freeze

      module_function

      def call(parsed)
        NoteData.each_node(parsed) do |node|
          next unless node.is_a?(Hash) && node['notes'].is_a?(Array)

          node['notes'] = node['notes'].flat_map { |note| read(note) }
        end
        parsed
      end

      def read(note)
        parts = parts(note.is_a?(String) ? note : note['text'].to_s)
        typed, others = parts.partition { |part, _separator| type(part) }
        return [note] if typed.empty?

        rest = others.join.sub(/(?:; |\. )\z/, '')
        [({ 'type' => 'text', 'text' => rest } unless rest.empty?),
         *typed.map { |part, _separator| { 'type' => type(part), 'text' => part } },].compact
      end

      # [[part, separator], ...]; what is quoted or between brackets is about something else
      def parts(text)
        found = []
        start = 0
        Text.each_top_level_match(text, SEPARATOR) do |match|
          found << [text[start...match.begin(0)], match[0]]
          start = match.end(0)
        end
        found << [text[start..], '']
      end

      def type(part)
        TYPES.find { |_type, pattern| pattern.match?(part) }&.first
      end
    end
  end
end
