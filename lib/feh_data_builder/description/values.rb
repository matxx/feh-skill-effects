# frozen_string_literal: true

module FehDataBuilder
  module Description
    # A computed amount: `number of foes within 2 spaces of unit × 3, + 5 (max 14)`.
    #
    # => { 'expr' => 'number of foes within 2 spaces of unit × 3, + 5', 'max' => 14, 'formula' => <Formula> }
    #
    # `expr` is for display; `formula` is there when the whole expression is understood. `aoe`: the amount also
    # counts for a Special triggered before combat.
    module Values
      TRAILING_LIMIT = /[,;]? (?<limit>max \d+%?)\z/
      AOE = /, including when dealing damage with a Special triggered before combat\z/
      # `number of spaces ... (max 4) × 2`: at most 8
      INNER_MAX = /\A(?<term>[^()]+) \(max (?<max>\d+)\) × (?<n>\d+)\z/
      EXCLUSION = /\Aexcluding stat (?:bonuses|penalties)\z/
      LIMITED_EXCLUSION = /\Amax \d+; excluding stat (?:bonuses|penalties)\z/
      LIMITS = /\A(?:(?:max|min):? \+?\d+%?(?:[;,] )?)+\.?\z/

      module_function

      def parse(text)
        if (inner = INNER_MAX.match(text))
          return parse("#{inner[:term]} × #{inner[:n]}").merge('expr' => text, 'max' => inner[:max].to_i * inner[:n].to_i)
        end

        expr, groups = expr_and_notes(text)
        node = { 'expr' => expr }
        groups.each do |group|
          if group.match?(LIMITS)
            node.merge!(limits(group))
          else
            (node['notes'] ||= []) << group
          end
        end
        read_suffixes(node)
        formula = Formula.parse(node['expr'])
        node['formula'] = formula if formula
        node
      end

      def expr_and_notes(text)
        expr, groups = Text.strip_trailing_groups(text.strip)
        # `number of Bonus effects active on foe + 10 (max 14; excluding stat bonuses)`
        groups = groups.flat_map { |group| group.match?(LIMITED_EXCLUSION) ? group.split('; ') : [group] }
        expr = qualify(expr, groups.delete(groups.grep(EXCLUSION).first)) if groups.any?(EXCLUSION)
        # `number of foes within 3 spaces of target (including target)`
        expr = qualify(expr, 'including target') if groups.delete('including target')
        [expr.delete_suffix(','), groups]
      end

      # before a trailing limit, which is only read at the end: `number of foes ..., max 3 (including target)`
      def qualify(expr, words)
        limit = expr[TRAILING_LIMIT]
        "#{expr.delete_suffix(limit.to_s)}, #{words}#{limit}"
      end

      # `number of ..., max 3`, `15% of foe's Atk, including when dealing damage with ...`
      def read_suffixes(node)
        if (match = TRAILING_LIMIT.match(node['expr']))
          node['expr'] = match.pre_match
          node.merge!(limits(match[:limit]))
        end
        node['aoe'] = true if node['expr'].match?(AOE)
        node['expr'] = node['expr'].sub(AOE, '').delete_suffix(' when Special triggers')
      end

      # `20% of unit's Atk`, read by the grammar of an effect
      def stat_share(percent, who, stat)
        { 'percent' => percent, 'of' => who, 'stat' => stat,
          'formula' => { 'percent' => percent, 'term' => { 'stat' => stat, 'of' => who } }, }
      end

      # `40% of unit's maximum HP`, not of the current HP
      def max_hp_share(percent, who)
        { 'percent' => percent, 'of' => who, 'stat' => 'max_hp',
          'formula' => { 'percent' => percent, 'term' => { 'max_hp' => who } }, }
      end

      # `max 9; min 0` => { 'max' => 9, 'min' => 0 }
      def limits(text)
        text.scan(/(max|min):? \+?(\d+)/).to_h { |kind, value| [kind, value.to_i] }
      end
    end
  end
end
