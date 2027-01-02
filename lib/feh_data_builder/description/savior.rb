# frozen_string_literal: true

module FehDataBuilder
  module Description
    # Who takes the place of whom: Savior, what triggers it, what stops it, and what it changes.
    module Savior
      AGAINST_ALLY = 'initiates combat against an ally (?:within (?<spaces>\d+) spaces of|(?<adjacent>adjacent to)) unit'
      CONDITIONS = [
        # `a foe uses sword or lance damage and initiates ...`, `a foe initiates ...`, `sword or lance foe initiates ...`
        [/\Aa foe uses (?<weapons>[a-z ,]+?)(?: damage)? and #{AGAINST_ALLY}\z/o, ->(m) { attack(m, 'weapons' => list(m[:weapons])) }],
        [/\Aa foe #{AGAINST_ALLY}\z/o, ->(m) { attack(m) }],
        [/\A(?:an? )?(?<weapons>[a-z ,]+?) foe #{AGAINST_ALLY}\z/o, ->(m) { attack(m, 'weapons' => list(m[:weapons])) }],
        [/\Afoe with Range = (?<range>\d) #{AGAINST_ALLY}\z/o, ->(m) { attack(m, 'range' => m[:range].to_i) }],
        [/\Afoe's Range = unit's Range and foe #{AGAINST_ALLY}\z/o, ->(m) { attack(m, 'range' => 'unit') }],
        [/\A(?<who>unit|foe) triggers Savior\z/, ->(m) { { 'type' => 'savior', 'who' => m[:who] } }],
        [/\ASavior (?:has|is) not triggered\z/, ->(_) { { 'type' => 'savior', 'who' => 'any', 'negated' => true } }],
      ].freeze
      EFFECTS = {
        'triggers Savior on unit' => { 'type' => 'keyword', 'keyword' => 'Savior', 'target' => { 'who' => 'unit' } },
        "foes' Savior effects will not trigger" => { 'type' => 'disable_foe_savior' },
        "unit's Savior effects will not trigger" => { 'type' => 'disable_savior', 'who' => 'unit' },
        'unit cannot be protected by Savior' => { 'type' => 'prevent_savior', 'who' => 'unit' },
      }.freeze
      # the words that start one of these effects in a list
      START = /foes' Savior effects will not trigger\b/i
      EXCLUDING = /\Aexcluding when (?:(?<who>unit|foe)'s Savior effect triggers|(?<who2>unit|foe) triggers "Savior")\.?\z/i

      # a skill which only protects from the weapons that this one does not
      OTHER_SAVIOR = /does not trigger when unit is equipped with "Savior" effects other than ?【P Save】/

      module_function

      # `When unit is in combat, foes' Savior effects will not trigger`: always so, Savior is about a combat of unit
      def normalize(text)
        text.gsub(/When unit is in combat, (?=foes' Savior)/i, '')
      end

      # `(Excluding when unit's Savior effect triggers.)`: a condition which stops the node
      def except(node, texts)
        found = texts.filter_map { |text| exception(text) }
        found = found.find { |condition| condition['type'] == 'other_savior_equipped' } || found.first
        node['except'] = found if found
      end

      def exception(text)
        return { 'type' => 'other_savior_equipped' } if text.match?(OTHER_SAVIOR)

        match = EXCLUDING.match(text)
        { 'type' => 'savior', 'who' => match[:who] || match[:who2] } if match
      end

      def attack(match, more = {})
        { 'type' => 'foe_attacks_ally', **more, 'within' => match[:adjacent] ? 1 : match[:spaces].to_i }
      end

      def list(text)
        text.split(/, (?:or |and )?| or | and /).map { |name| name.strip.sub(/\Aan? /, '').delete_suffix(' damage') }.reject(&:empty?)
      end
    end
  end
end
