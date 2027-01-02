# frozen_string_literal: true

module FehDataBuilder
  module Description
    # What a note tells of the amount of its own effect:
    # - `deals damage = value of Def【Great Talent】 (max 9; excluding ...)`: a limit. In `(X = ...; max 5)` it is the
    #   limit of X, see NoteData;
    # - `max 14; if unit triggers Savior, value is treated as 14`: `treated_as`, with its condition;
    # - `reduces damage from foe's attacks by 15 (including area-of-effect Specials; ...)`, `unit deals +25 damage
    #   (including ...)`: also counts for them.
    #
    # The note at the end of a clause is about its last effect, the one it follows, even when that one is not understood.
    module NoteLimits
      AOE = /\A(?:including (?:from )?area-of-effect Specials|including when dealing damage with (?:a Special triggered before combat|an area-of-effect Special)(?:, in which case .+)?)\z/i
      DEFINITION = /\b[XYZ] = /

      module_function

      def call(clause, texts)
        node = owner(clause)
        parts = texts.flat_map { |text| text.delete_suffix('.').split('; ').take_while { |part| !part.match?(DEFINITION) } }
        limits(node, parts)
        include_target(node, clause['notes']) if texts.include?('including target')
        node['aoe'] = true if aoe?(node, texts)
      end

      # `penalty = 5 + number of foes within 3 spaces of target (including target)`
      def include_target(node, notes)
        amounts = amounts(node)
        NoteData.each_node(amounts) do |one|
          count = one['count'] if one.is_a?(Hash)
          count['include'] = 'target' if count && count['of'] == 'target'
        end
        amounts.each { |amount| amount['expr'] += ', including target' }
        notes.reject! { |note| NoteData.texts('notes' => [note]) == ['including target'] }
      end

      def owner(node)
        node = (node['also'] || node['effects']).last while node['effects']
        node
      end

      def aoe?(node, texts)
        %w[damage damage_reduction].include?(node['type']) && texts.any? { |text| text.split('; ').any?(AOE) }
      end

      def limits(node, parts)
        amounts = amounts(node)
        replace(amounts, parts)
        limits = parts.grep(Values::LIMITS).map { |part| Values.limits(part) }.reduce({}, :merge)
        cap_variable(node, limits) if limits.any?
        amounts.each { |amount| amount.merge!(limits) { |_, own, _| own } }
      end

      # `deals +X damage (max 15; X = ...)`: another effect can use X without this limit
      def cap_variable(node, limits)
        name = node['value']
        return unless name.is_a?(String) && name.match?(/\A[XYZ]\z/)

        node['value'] = { 'expr' => name, 'formula' => { 'variable' => name }, **limits }
      end

      # `max 14; if unit triggers Savior, value is treated as 14`
      def replace(amounts, parts)
        match = parts.filter_map { |part| NoteData::TREATED_AS.match(part) }.first
        return unless match

        condition = NoteData.case_condition(match[:case])
        amounts.each { |amount| amount['treated_as'] = { 'if' => condition, 'value' => match[:n].to_i } }
      end

      def amounts(node)
        [node['value'], node['percent'], *Array(node['items']).map { |item| item['value'] }].grep(Hash)
      end
    end
  end
end
