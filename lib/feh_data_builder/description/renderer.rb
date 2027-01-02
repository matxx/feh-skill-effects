# frozen_string_literal: true

module FehDataBuilder
  module Description
    # Render a parsed description as a short bullet list, with `{icon}` placeholders
    # for a front end to replace: `{unit}`, `{ally}`, `{allies}`, `{foe}`, `{foes}`, `{initiates}`...
    #
    #   - if {unit}{initiates} or {foe} HP ≥ 75%:
    #     - {unit} A/S/D/R+14{*:number of foes within 3 rows or 3 columns centered on unit × 3, + 5 (max 14)}
    #     - [Potent Follow X%]
    #
    # A computed amount shows its cap (∞ when it has none), followed by `{*:<calculation>}`,
    # for the front end to show as an asterisk with the calculation on hover.
    module Renderer
      # they can hold the definition of a variable
      UNTYPED_NOTES = %w[text reminder].freeze
      WHO = {
        'unit' => '{unit}', 'foe' => '{foe}', 'target' => '{target}', 'target_ally' => '{ally}', 'that_ally' => '{ally}',
        'ally' => '{ally}', 'allies' => '{allies}', 'foes' => '{foes}',
        'those_allies' => '{allies}', 'those_foes' => '{foes}', 'adjacent' => '{allies}',
        'unit_or_ally' => '{unit}/{ally}', 'nearest_foes' => 'closest {foes}', 'nearest_ally' => 'closest {ally}', 'pair_up_cohort' => 'Pair Up cohort', 'support_partner' => 'support partner', 'partner_or_ally' => 'support partner or {ally}',
        'most_damaged_ally' => 'most damaged {ally}', 'those_units' => 'them',
        'unit_and_target' => '{unit} and {target}',
      }.freeze
      TIMINGS = {
        'start_of_turn' => 'start of turn', 'start_of_turn_and_after_action' => 'start of turn and after action',
        'start_of_phase' => 'start of player/enemy phase', 'start_of_player_phase' => 'start of player phase',
        'start_of_enemy_phase' => 'start of enemy phase', 'start_of_combat' => 'start of combat',
        'after_combat' => 'after combat', 'combat' => nil, 'special_triggers' => 'when Special triggers',
        'start_of_odd_turn' => 'start of odd turns', 'start_of_even_turn' => 'start of even turns',
        'start_of_turn_1' => 'start of turn 1', 'after_action' => 'after action', 'after_canto' => 'after Canto',
        'before_combat' => 'before combat', 'after_start_of_turn' => 'after start-of-turn effects',
        'after_start_of_phase' => 'after start-of-turn effects (player/enemy phase)',
        'after_action_or_raid_defense' => 'after action (or start of enemy phase in Aether Raids defense)',
        'after_action_and_canto' => 'after action and after Canto',
        'after_team_combat' => "after any combat of unit's team",
        'after_start_of_turn_or_raid_defense' =>
          'after start-of-turn effects (or turn 1 of enemy phase in Aether Raids defense)',
        'after_start_of_enemy_phase' => 'after start-of-turn effects (enemy phase)',
      }.freeze
      ASSIST_MOVES = {
        'reposition' => '{ally} moves to the opposite side of {unit}', 'push' => '{ally} pushed N away',
        'pivot' => '{unit} moves to the opposite side of {ally}', 'draw_back' => '{unit} moves 1 away from {ally}',
        'follow' => "{ally} takes {unit}'s previous space",
      }.freeze
      SCOPES = { 'combat' => nil, 'next_action' => 'until next action', 'turn' => 'for 1 turn',
                 'after_combat' => 'after combat', }.freeze
      ALL_STATS = %w[atk spd def res].freeze

      module_function

      def render(parsed)
        parsed['body'].flatten.flat_map { |sentence| sentence(sentence, 0) }.join("\n")
      end

      def sentence(node, depth)
        return [] if node['rule'] || (node['notes'] && !node.key?('effects'))
        return style(node, depth) if node.key?('style')
        return gain(node, depth) if node.key?('gain')

        header = [TIMINGS[node['timing']], node['if'] && "if #{condition(node['if'])}",
                  node['for'] && "for #{target(node['for'])}",].compact
        lines = effect_lines(node)
        return lines.map { |line| bullet(line, depth) } if header.empty?

        [bullet("#{header.join(', ')}:", depth), *lines.map { |line| bullet(line, depth + 1) },
         *Array(node['also']).flat_map { |also| sentence(also, depth + 1) },]
      end

      def effect_lines(node)
        outer = @variables
        @variables = (outer || {}).merge(variables(node).to_h { |definition| [definition[0], definition] })
        lines = Array(node['effects']).flat_map do |effect|
          next sentence(effect, 0) if effect.key?('effects')

          duration = SCOPES[effect['duration']]
          ["#{effect(effect)}#{" (#{duration})" if duration}"]
        end
        @variables = outer
        scope = SCOPES[node['scope']]
        lines[-1] = "#{lines[-1]} (#{scope})" if scope && lines.any?
        lines
      end

      def gain(node, depth)
        [bullet("#{target(node['gain'])} gain:", depth), *node['skill'].flat_map { |child| sentence(child, depth + 1) }]
      end

      def style(node, depth)
        [bullet("{style} #{node['style']}#{" if #{condition(node['if'])}" if node['if']}:", depth), *node['body'].flat_map { |child| sentence(child, depth + 1) }]
      end

      def bullet(text, depth)
        "#{'  ' * depth}- #{text}"
      end

      def variables(node)
        [*Array(node['notes']), *Array(node['effects']).flat_map { |effect| Array(effect['notes']) }]
          .select { |note| UNTYPED_NOTES.include?(note['type']) }
          .filter_map { |note| Dragonflowers::TABLE.match?(note['text']) ? "X = #{note['text']}" : note['text'][/\A[XYZ] = .*/m] }
      end

      def condition(node)
        return node['any'].map { |part| condition(part) }.join(' or ') if node['any']
        return node['all'].map { |part| condition(part) }.join(' and ') if node['all']

        who = WHO.fetch(node['who'], node['who'])
        case node['type']
        when 'initiates' then "#{who}{initiates}"
        when 'savior' then "#{node['who'] == 'any' ? 'nobody' : who} triggers [Savior]"
        when 'dragonflowers' then "#{who} Dragonflowers #{node['op']} #{node['value']}"
        when 'hp_percent' then "#{who} HP #{node['op']} #{node['value']}%"
        when 'near_support' then "support partner ≤#{node['within']} of {unit}"
        when 'near_support_pair' then "two {allies} in a support-partner pair#{" ≤#{node['within']} of {unit}" if node['within']}"
        when 'support_on_map' then "#{'no ' if node['negated']}support partner#{" (#{node['rank']})" if node['rank']} on map"
        when 'near_terrain' then "#{node['terrain'].map { |kind| TERRAINS[kind] }.join('/')} ≤#{node['within']} of #{WHO.fetch(node['who'], '{unit} or {foe}')}"
        when 'on_vein' then "#{who} #{'not ' if node['negated']}on #{'allied ' if node['by']}[Divine Vein#{" (#{node['vein']})" if node['vein']}]"
        when 'no_vein' then "no allied [Divine Vein (#{node['veins'].join('/')})]"
        when 'any_ally_hp' then "{ally} HP #{node['op']} #{node['value']}%"
        when 'hp_full' then "#{who} HP #{'not ' unless node['full']}full"
        when 'stat_compare' then stat_compare(node)
        when 'stat_threshold' then "#{who} #{stat_name(node['stat'])} #{node['op']} #{node['value']}"
        when 'acted' then "#{who} #{node['negated'] ? 'has not acted' : 'acted'}"
        when 'near_ally' then near_ally(node)
        when 'status_active' then "[#{node['status']}] on #{who}"
        when 'range' then "#{who} range #{node['range']}"
        when 'count_compare' then "#{node['expr']} #{node['op']} #{node['value']}"
        when 'stat_sum_compare'
          left, right = %w[stats other_stats].map { |key| node[key].map { |stat| stat_name(stat) }.join('+') }
          "#{who} #{left} #{node['op']} #{WHO[node['other']]} #{right}#{signed(node['plus']) unless node['plus'].zero?}"
        when 'first_combat_of_turn' then "#{who} first combat of the turn#{" started by #{WHO[node['by']]}" if node['by']}".strip
        when 'potent_check' then "Spd check -#{node['spd']} allows a follow-up"
        when 'stat_check' then "a skill compares #{stat_name(node['stat'])}"
        when 'variable' then "#{node['var']} #{node['op']} #{node['value']}"
        when 'assist_used' then "#{node['kinds'].join('/')} Assist used#{' by or on {unit}' if node['targets_unit']}"
        when 'weapon' then "#{who} #{'not ' if node['negated']}#{node['weapons'].join('/')}"
        when 'text' then node['text']
        else "#{who} #{node['type'].tr('_', ' ')}".strip
        end
      end

      def stat_compare(node)
        plus = node['plus'] ? signed(node['plus']) : ''
        "#{WHO[node['who']]} #{stat_name(node['stat'])} #{node['op']} #{WHO[node['other']]} #{stat_name(node['other_stat'])}#{plus}"
      end

      def near_ally(node)
        area = node['rows'] ? "#{node['rows']}×#{node['columns']}" : "≤#{node['within']}"
        "#{'no ' if node['negated']}#{"#{node['move']} " if node['move']}{ally} #{area} of #{WHO[node['who']]}"
      end

      def effect(node)
        case node['type']
        when 'grant', 'inflict'
          "#{target(node['target'])} #{'additional ' if node['additional']}" \
          "#{node['items'].map { |item| item(item, node['type']) }.join(', ')}"
        when 'move_away' then "#{WHO[node['who']]} moves #{node['value']} away"
        when 'follow' then "{foe} takes {unit}'s previous space"
        when 'swap_spaces' then "{unit} and #{node['with'] == 'foe' ? '{foe}' : 'support partner'} swap spaces"
        when 'disable_foe_savior' then 'no [Savior] for {foes}'
        when 'disable_savior', 'prevent_savior' then "no [Savior] #{node['type'] == 'disable_savior' ? 'by' : 'for'} {unit}"
        when 'attack_area' then "attack foes ≤#{node['within']} and #{node['rows']}×#{node['rows']}, any range"
        when 'difficult_terrain' then "spaces #{node['diagonal'] ? 'diagonally adjacent to' : "within #{node['within']} spaces of"} {unit}: difficult terrain for {foes}"
        when 'self_damage' then "{unit} takes #{value(node['value'])} damage at start of combat"
        when 'damage_cap' then "damage from {foe}#{{ 'follow_up' => ' follow-up', 'first' => ' first attack' }[node['on']]} max #{node['value']}"
        when 'special_defense_percent' then "{foe} Def/Res -#{node['percent']}% (Special)"
        when 'special_damage_percent' then "+#{node['percent']}% damage (Special)"
        when 'special_drain' then "{unit} heal #{node['percent']}% of damage dealt"
        when 'special_aoe' then "area damage #{node['percent']}% of ({unit} Atk - {foe} Def/Res) before combat"
        when 'apply_vein' then "[Divine Vein (#{node['vein']})] #{vein_area(node['area'])} for #{node['turns']} turn#{'s' if node['turns'] > 1}"
        when 'prevent_warp' then "{foes}#{" range #{node['range']}" if node['range']} cannot warp ≤#{node['within']} of {unit}"
        when 'great_talent' then "#{target(node['target'])} #{stats(node['stats'])} [Great Talent]+#{node['value']}"
        when 'stats' then "#{stats(node['stats'])}+#{node['value']}"
        when 'keyword', 'potent_follow' then "[#{node['keyword']}]#{" #{target(node['target'])}" if node['target']}"
        when 'follow_up_threshold'
          "#{WHO.fetch(node['who'], node['who'])} follow-up Spd gap #{node['value'].is_a?(Hash) ? "+#{value(node['value'])}" : signed(node['value'])}"
        when 'special_cooldown' then format('Special cooldown %+d', node['value'])
        when 'cooldown_count' then "#{target(node['target'] || { 'who' => 'unit' })} cooldown #{signed(node['value'])}"
        when 'special_charge' then "#{target(node['target'])} Special charge #{signed(node['value'])}#{per(node['per'])}"
        when 'damage' then "+#{value(node['value'])} damage"
        when 'special_damage' then "+#{value(node['value'])} Special damage"
        when 'damage_reduction' then damage_reduction(node)
        when 'heal' then "#{target(node['target'])} heal #{value(node['value'])}"
        when 'assist_move' then ASSIST_MOVES.fetch(node['kind']).sub('N', node['spaces'].to_s)
        when 'effective' then "effective vs #{node['against'].join('/')}"
        when 'phantom_stat' then "#{WHO[node['who']]} #{stat_name(node['stat'])} counts as +#{node['value']} when compared"
        when 'prevent_counter', 'prevent_follow_up', 'follow_up', 'attacks_twice', 'prevent_special'
          "#{WHO.fetch(node['who'].to_s, node['who'])} #{node['type'].tr('_', ' ')}".strip
        when 'extra_movement' then "#{target(node['target'])} +#{node['value']} movement"
        when 'reflect_damage' then "next attack +damage reduced#{' from {foe} first attack' if node['strikes'] == 'first'}"
        when 'stat_percent' then "#{'{foe} ' if node['who'] == 'foe'}#{stats(node['stats'])}#{format('%+d', node['percent'])}%"
        when 'guidance' then "{allies} ≤#{node['ally_within']} warp ≤#{node['within']} of {unit}"
        when 'warp'
          of = node['of'] ? WHO.fetch(node['of'], node['of']) : "{ally}#{" ≤#{node['ally_within']}" if node['ally_within']}"
          "warp ≤#{node['within']} of #{of}#{' on [Divine Vein]' if node['vein']}"
        when 'damage_scale' then "damage from #{WHO[node['who']]} ×#{node['percent']}%"
        when 'precombat_heal' then "{unit} heal #{value(node['value'])} as combat begins"
        when 'damage_taken' then "#{WHO[node['who']]} suffers +#{value(node['value'])} damage"
        when 'reduce_status_effect' then "[#{node['status']}] -#{node['percent']}%"
        when 'neutralize_extra_movement' then 'neutralize the extra movement of this skill'
        when 'text' then node['text']
        else node['type'].tr('_', ' ') + (node['count'] ? " #{node['count']}" : '') + (node['what'] ? " #{node['what'].tr('_', ' ')}" : '')
        end
      end

      TERRAINS = { 'vein' => 'Divine Vein', 'difficult' => 'difficult terrain', 'defensive' => 'defensive terrain',
                   'impassable' => 'impassable terrain', }.freeze

      def vein_area(area)
        of = WHO.fetch(area['of'], area['of'])
        of += " with lowest #{stat_name(area['lowest'])}" if area['lowest']
        return "#{area['line']}×#{area['rows']} on #{of}" if area['line']
        return "on and diagonal to #{of}" if area['diagonal']
        return "=#{area['at']} of #{of}" if area['at']
        return "≤#{area['within']} of #{of}" if area['within']

        "#{area['square'] ? 'square' : 'cross'} #{area['square'] || area['cross']}×#{area['square'] || area['cross']} on #{of}"
      end

      # `per attack`: every attack of the combat; `per unit's attack`: only the attacks of unit
      def per(kind)
        { 'attack' => '/attack', 'unit_attack' => '/{unit} attack', 'foe_attack' => '/{foe} attack' }.fetch(kind, '')
      end

      def signed(amount)
        return format('%+d', amount) if amount.is_a?(Integer)
        return "+#{value(amount)}" if amount.is_a?(Hash)

        amount.to_s.start_with?('-') ? amount.to_s : "+#{amount}"
      end

      def damage_reduction(node)
        amount = node['percent'] ? "#{value(node['percent'])}%" : value(node['value'])
        "-#{amount} damage from #{node['from'].sub("foe's ", '{foe} ')}"
      end

      def item(item, type = 'grant')
        return "[#{item['status']}]" if item['status']
        return "“#{item['effect']}”" if item['effect']

        amount = item['value']
        sign = if amount.is_a?(Integer) && amount.negative? then ''
               elsif type == 'inflict' then '-'
               else '+'
               end
        "#{stats(item['stats'])}#{sign}#{value(amount)}"
      end

      def stat_name(stat)
        stat == 'hp' ? 'HP' : stat.capitalize
      end

      def stats(list)
        list.sort == ALL_STATS.sort ? 'A/S/D/R' : list.map { |stat| stat_name(stat) }.join('/')
      end

      def value(amount)
        return variable(amount) if amount.is_a?(String)
        return amount.to_s unless amount.is_a?(Hash)
        return "#{amount['percent']}% of #{WHO[amount['of']]} #{stat_name(amount['stat'])}" if amount['stat']
        return "#{amount['percent']}% of stat difference" if amount['percent']

        detail = [amount['expr'], amount['max'] && "(max #{amount['max']})",
                  amount['min'] && "(min #{amount['min']})",].compact.join(' ')
        computed(amount['max'], detail)
      end

      # `X` defined by a note of the sentence (`X = ...; max 6`)
      def variable(name)
        definition = @variables&.[](name)
        return name unless definition

        computed(definition[/\bmax (\d+)/, 1], definition)
      end

      def computed(cap, detail)
        "#{cap || '∞'}{*:#{detail}}"
      end

      def target(node)
        return node['text'] if node['who'] == 'text'

        who = WHO.fetch(node['who'], node['who'])
        area = if node['rows'] then " #{node['rows']}×#{node['columns']}"
               elsif node['within'] then " ≤#{node['within']}"
               elsif node['cardinal'] then ' in line'
               end
        # the unit itself needs no Savior
        joint = node['savior_status'] ? ', and ' : '+'
        include = node['include'] ? "#{WHO[node['include']]}#{joint}" : ''
        range = node['range'] && " range #{node['range']}"
        move = node['move'] && "#{Array(node['move']).join('/')} "
        status = node['status'] && " with [#{node['status']}]"
        savior = node['savior_status'] && ' with a Savior skill or [Savior]'
        scope = SCOPES[node['scope']]
        of = node['of'] && " of #{WHO.fetch(node['of'], node['of'].tr('_', ' '))}"
        best = node['highest'] || node.dig('otherwise', 'highest')
        best &&= " with the highest #{best.map { |stat| stat_name(stat) }.join('+')}"
        splash = node['splash'] && " +{foes} ≤#{node['splash']}"
        filter = node['filter'] && " with #{stat_name(node['filter']['stat'])} #{node['filter']['op']} {unit}"
        "#{include}#{move}#{who}#{range}#{best}#{area}#{of}#{splash}#{' on map' if node['map']}#{status}#{savior}#{filter}#{" (#{scope})" if scope}"
      end
    end
  end
end
