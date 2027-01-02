# frozen_string_literal: true

module FehDataBuilder
  module Description
    # What an Emblem Hero gives to the Special of the Hero it is engaged with.
    module Engage
      # one Canto for each Range
      CANTO = /Enables ?【Canto \(X\)】\.\s+If unit's Range = 1, X = (?<melee>\d); otherwise, X = (?<ranged>\d)\./
      SPACES = "the number of spaces from unit's space to foe's space"
      CONDITIONS = [
        [/\Aunit initiates combat, if (?<foe>foe initiates combat and #{SPACES} ≥ \d, or) (?<near>it is unit's first or second combat this turn initiated by foe where #{SPACES} ≤ \d)\z/o,
         lambda { |m|
           far = Conditions.parse_text(m[:foe].delete_suffix(', or'))
           { 'any' => [{ 'type' => 'initiates', 'who' => 'unit' }, far, Conditions.read_atom(m[:near])] }
         },],
        [/\Afoe initiates combat and #{SPACES} ≥ (?<far>\d), or if it is unit's first combat this turn initiated by foe where #{SPACES} ≤ (?<near>\d)\z/o,
         lambda { |m|
           { 'any' => [{ 'all' => [{ 'type' => 'initiates', 'who' => 'foe' }, distance('≥', m[:far])] },
                       { 'all' => [{ 'type' => 'first_combat_of_turn', 'who' => 'unit', 'by' => 'foe', 'within' => m[:near].to_i }, distance('≤', m[:near])] },] }
         },],
      ].freeze
      EFFECTS = [
        [/\Areduces Special damage by (?<n>\d+)\z/i,
         ->(m) { { 'type' => 'damage', 'value' => -m[:n].to_i, 'timing' => 'special_triggers' } },],
      ].freeze

      MELEE = { 'type' => 'range', 'who' => 'unit', 'range' => 1 }.freeze
      # notes which are one more condition
      ONLY = {
        /(?:\A|; )triggers only when unit's Range = 1(?:;|\z)/i => MELEE,
        /(?:\A|; )does not trigger when equipped with an area-of-effect Special(?:;|\z)/i =>
          { 'type' => 'aoe_special', 'who' => 'unit', 'negated' => true },
        /(?:\A|; )excludes cavalry with Range = 2(?:;|\z)/i =>
          { 'any' => [*%w[infantry armored flying].map { |move| { 'type' => 'move', 'who' => 'unit', 'move' => move } }, MELEE] },
      }.freeze

      module_function

      def normalize(text)
        text.gsub(CANTO, 'If unit\'s Range = 1, enables【Canto (\k<melee>)】. If unit\'s Range = 2, enables【Canto (\k<ranged>)】.')
      end

      def distance(operator, spaces)
        { 'type' => 'distance', 'who' => 'unit', 'op' => operator, 'spaces' => spaces.to_i }
      end

      # `(once per turn; triggers only when unit's Range = 1)`: `only_if`, a condition besides the ones of the node
      def only(node, texts)
        found = Marshal.load(Marshal.dump(conditions(texts)))
        node['only_if'] = found.one? ? found.first : { 'all' => found } if found.any?
      end

      def conditions(texts)
        ONLY.select { |pattern, _| texts.any? { |text| text.match?(pattern) } }.values
      end
    end
  end
end
