# frozen_string_literal: true

module FehDataBuilder
  module Description
    # Divine Veins: effects applied to spaces of the map.
    #
    # An effect applies one: `applies【Divine Vein (Stone)】to unit's space and spaces within 2 spaces of unit for 1 turn`
    # => { 'type' => 'apply_vein', 'vein' => 'Stone', 'area' => { 'of' => 'unit', 'within' => 2 }, 'turns' => 1 }
    #
    # A definition says what a space does. Its first node tells to whom: `{ 'space' => 'allies' }` or `'foes'`; in the
    # rest, `unit` is a unit of the team that applied the vein and `foe` a foe, one of them being on the space.
    module Veins
      NAME = /【?Divine Vein \((?<vein>[A-Z][a-z]+)\)】?/
      APPLY = /\Aapplies ?#{NAME} ?(?:to|on) (?<rest>.+)\z/i
      # a parenthesis, which may hold the name of a vein
      GROUP = / ?\((?<text>(?:[^()]|\([^()]*\))*)\)/
      LASTS = /\A(?<area>.+?) for (?<turns>\d) turns?(?<after> after combat)?\z/
      CENTER = "(?<of>unit|foe|target)(?:'s space)?"
      ORIENTATION = /\A(?:oriented left to right )?based on (?:the )?direction unit is facing\z/

      AREAS = [
        [/\Aunit's space and (?:on )?(?:each space|spaces) within (?<n>\d) spaces of unit\z/,
         ->(m) { { 'of' => 'unit', 'within' => m[:n].to_i } },],
        [/\A(?<of>foe|target)'s space and (?:on )?each space within (?<n>\d) spaces of (?:that|foe's|target's) space\z/,
         ->(m) { { 'of' => m[:of], 'within' => m[:n].to_i } },],
        [/\Aclosest foes' spaces and (?:on )?each space within (?<n>\d) spaces of those spaces\z/,
         ->(m) { { 'of' => 'nearest_foes', 'within' => m[:n].to_i } },],
        [/\Aspaces within (?<n>\d) rows (?<join>and|or) \k<n> columns centered on #{CENTER}\z/,
         ->(m) { { 'of' => m[:of], (m[:join] == 'and' ? 'square' : 'cross') => m[:n].to_i } },],
        [/\Aspaces (?<n>\d) spaces away from #{CENTER}(?: after movement)?\z/,
         ->(m) { { 'of' => m[:of], 'at' => m[:n].to_i } },],
        [/\Aspaces (?<n>\d) spaces away from both unit and (?<ally>certain target ally within \d spaces of unit)\z/,
         ->(m) { { 'of' => 'unit', 'at' => m[:n].to_i, 'and_of' => { 'who' => 'text', 'text' => m[:ally] } } },],
        [/\Aspaces (?<n>\d) spaces away from (?:the )?foes with the lowest (?<stat>Def|Res) among (?:those that are|foes) closest to unit\z/,
         ->(m) { { 'of' => 'nearest_foes', 'lowest' => Vocabulary.stats(m[:stat]).first, 'at' => m[:n].to_i } },],
        [/\Aspaces of foes with the lowest (?<stat>Def|Res) among foes closest to unit and to spaces within (?<n>\d) spaces of those foes\z/,
         ->(m) { { 'of' => 'nearest_foes', 'lowest' => Vocabulary.stats(m[:stat]).first, 'within' => m[:n].to_i } },],
        [/\A(?<n>\d) spaces in a line centered on foe's space(?<behind> and on the \k<n> spaces behind those spaces)?\z/,
         ->(m) { { 'of' => 'foe', 'line' => m[:n].to_i, 'rows' => m[:behind] ? 2 : 1 } },],
        [/\Afoe's space and each space diagonally adjacent to foe's space\z/,
         ->(_) { { 'of' => 'foe', 'diagonal' => true } },],
        [/\Aunit's space and that ally's space\z/, ->(_) { { 'of' => 'unit_and_ally', 'within' => 0 } }],
        [/\Athat space\z/, ->(_) { { 'of' => 'unit', 'within' => 0 } }],
      ].freeze

      EXCLUDED = {
        /spaces occupied by a foe/ => 'foes',
        /destructible terrain,? other than Divine Vein(?: \([A-Z][a-z]+\))?/ => 'destructible',
        /warp spaces in Rival Domains/ => 'warp_spaces',
      }.freeze

      EXCLUDED_VEIN = /spaces (?:with|that have had) ?#{NAME} ?applied(?: by this effect)?/
      # already out of an area which is 2 spaces away from both
      NEAR_BOTH = 'spaces adjacent to or occupied by unit or target ally'

      module_function

      # => [effect, scope or nil], or nil when `text` does not apply a vein in a known way
      def parse(text)
        match = APPLY.match(text)
        lasts = match && LASTS.match(match[:rest].gsub(GROUP, ''))
        area = lasts && area(lasts[:area])
        return unless area

        node = { 'type' => 'apply_vein', 'vein' => match[:vein], 'area' => area, 'turns' => lasts[:turns].to_i }
        [node.merge(notes(match[:rest])), lasts[:after] && 'after_combat']
      end

      def notes(text)
        groups = text.scan(GROUP).flatten.grep_v(ORIENTATION)
        groups.any? ? { 'notes' => groups.map { |group| { 'type' => 'text', 'text' => group } } } : {}
      end

      def area(text)
        AREAS.each do |pattern, builder|
          match = pattern.match(text)
          return builder.call(match) if match
        end
        nil
      end

      # The spaces that a note leaves out, on the vein this note follows
      def exclude(node, texts)
        node = node['also'].last if node['also']
        node = node['effects'].last if node['effects']
        return unless node && node['type'] == 'apply_vein'

        texts.grep(/\Aexclud(?:es|ing) /).each { |text| node.merge!(excluded(text)) }
      end

      def excluded(text)
        kinds = EXCLUDED.filter_map { |pattern, kind| kind if text.match?(pattern) }
        vein = EXCLUDED_VEIN.match(text)
        { **(kinds.any? ? { 'exclude' => kinds } : {}), **(vein ? { 'exclude_vein' => vein[:vein] } : {}) }
      end

      # the words of an exclusion which are not read
      def excluded_rest(text, area)
        known = [*EXCLUDED.keys, EXCLUDED_VEIN, *(NEAR_BOTH if area && area['and_of'] && area['at'].to_i >= 2)]
        text.sub(/\Aexclud(?:es|ing) /i, '').gsub(Regexp.union(known), '').gsub(/,|\b(?:and|or)\b/, '').strip
      end

      DEFINITION = /\AApplies the following (?:effects|status) on space(?: for (?<side>unit and allies|foes))?:\s*/
      # the same words as in the other descriptions
      WORDS = {
        /\bon foes and foes suffer\b/ => 'on foe and foe suffers',
        /, and also, as combat begins, deals an additional (\d+) damage to foe/ =>
          '. Deals \1 damage to foe as combat begins',
        /\bInflicts (\S+) and (Special cooldown charge -\d on foe per attack)/ => 'Inflicts \1 on foe and inflicts \2',
        /percentage of (?=non-Special)/ => "percentage of foe's ",
        /(?<=destroying the Divine Vein) \([A-Z][a-z]+\)/ => '',
      }.freeze

      # yields the text to parse
      def definition(text)
        match = DEFINITION.match(text)
        return yield(text) unless match

        text = WORDS.reduce(match.post_match) { |result, (from, to)| result.gsub(from, to) }
        [{ 'space' => match[:side] == 'unit and allies' ? 'allies' : 'foes' }, *yield(text.sub(/\A./, &:upcase))]
      end
    end
  end
end
