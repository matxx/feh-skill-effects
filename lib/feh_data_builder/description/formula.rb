# frozen_string_literal: true

module FehDataBuilder
  module Description
    # The tree of a computed amount: `number of foes within 2 spaces of unit × 3, + 5`.
    #
    # => { 'sum' => [{ 'product' => [{ 'count' => { 'who' => 'foes', 'within' => 2 } }, 3] }, 5] }
    #
    # The nodes are described in docs/design.md. A comma before an operator applies it to all that precedes
    # (`A - B, × 2` is `(A - B) × 2`). nil when a part is not understood: nothing is guessed.
    module Formula
      STAT = '(?:HP|Atk|Spd|Def|Res)'
      WHO = '(?:unit|foe|target|ally)'
      START = ' (?:at (?:the )?start of combat|before combat)'
      TERMS = [
        *Equivalents::TERMS,
        *Idioms::TERMS,
        *Restatements::TERMS,
        *Rewordings::TERMS,
        *Variants::TERMS,
        *Dragonflowers::TERMS,
        *Refines::TERMS,
        [/\A\d+%?\z/, ->(m) { m[0].to_i }],
        [/\A\d+\.\d+\z/, ->(m) { m[0].to_f }],
        [/\A(?<name>[XYZ])\+(?<n>\d+)\z/, ->(m) { { 'sum' => [{ 'variable' => m[:name] }, m[:n].to_i] } }],
        [/\A[ABXYZ]\z/, ->(m) { { 'variable' => m[0] } }],
        [/\A(?<n>\d+|[XYZ])% of (?<term>.+)\z/, lambda { |m|
          term = parse(m[:term])
          term && { 'percent' => m[:n].match?(/\d/) ? m[:n].to_i : { 'variable' => m[:n] }, 'term' => term }
        },],
        [/\A(?<a>#{WHO}'s #{STAT}) minus (?<b>#{WHO}'s #{STAT})(?: during combat)?\z/o, ->(m) { minus(parse(m[:a]), parse(m[:b])) }],
        [/\A(?<of>#{WHO})'s (?<stat>#{STAT})(?<start>#{START})?\z/o, ->(m) { stat(m[:of], m[:stat], start: m[:start]) }],
        [/\A(?:(?<of>#{WHO})'s )?current HP\z/o, ->(m) { { 'stat' => 'hp', 'of' => m[:of] || 'unit', 'at' => 'current' } }],
        [/\Aunit's current HP-(?<n>\d+)\z/, ->(m) { minus({ 'stat' => 'hp', 'of' => 'unit', 'at' => 'current' }, m[:n].to_i) }],
        [/\AHP restored to target\z/, ->(_) { { 'hp_restored' => 'target' } }],
        [/\Ahalf (?<term>.+)\z/, ->(m) { (term = parse(m[:term])) && { 'percent' => 50, 'term' => term } }],
        [%r{\A(?:the )?greater of (?<of>#{WHO})'s (?<a>#{STAT})(?: or |/)(?<b>#{STAT})(?<start>#{START})?\z}o,
         ->(m) { { 'greatest' => [m[:a], m[:b]].map { |name| stat(m[:of], name, start: m[:start]) } } },],
        [/\A(?:the )?greater of (?<of>#{WHO})'s (?<a>#{STAT}) or (?<other>#{WHO})'s (?<b>#{STAT})(?<start>#{START})?\z/o,
         ->(m) { { 'greatest' => [[m[:of], m[:a]], [m[:other], m[:b]]].map { |who, name| stat(who, name, start: m[:start]) } } },],
        [/\A(?:the )?greater of (?<of>#{WHO})'s or (?<other>#{WHO})'s (?<b>#{STAT})(?<start>#{START})?\z/o,
         ->(m) { { 'greatest' => [m[:of], m[:other]].map { |who| stat(who, m[:b], start: m[:start]) } } },],
        [/\Adistance from unit to foe\z/, ->(_) { { 'distance' => 'foe' } }],
        # the stats compared by the condition of the clause
        [/\Adifference between stats(?<start>#{START})?\z/o, ->(m) { { 'difference' => 'compared', 'at' => m[:start] && 'start_of_combat' }.compact }],
        # nothing when the foe has more: `if unit's Spd < foe's Spd, treats Spd difference as 0`
        [/\Aunit's (?<stat>#{STAT}) advantage\z/o, ->(m) { { 'difference' => Vocabulary.stats(m[:stat]).first, 'min' => 0 } }],
        [/\Adifference between (?<stat>#{STAT}) stats of combat target\z/o,
         ->(m) { { 'difference' => Vocabulary.stats(m[:stat]).first, 'of' => 'combat_target' } },],
        [/\Adifference between (?<stat>#{STAT}) stats(?<start>#{START})?\z/o,
         ->(m) { { 'difference' => Vocabulary.stats(m[:stat]).first, 'at' => m[:start] && 'start_of_combat' }.compact },],
        [/\Adifference between (?<stat>#{STAT}) stats \((?<a>#{WHO})'s \k<stat> minus (?<b>#{WHO})'s \k<stat>\)(?<start>#{START})?\z/o,
         ->(m) { minus(stat(m[:a], m[:stat], start: m[:start]), stat(m[:b], m[:stat], start: m[:start])) },],
        [/\Anumber of spaces from start position to end position of (?<who>unit|foe|whoever initiated combat)\z/,
         ->(m) { { 'spaces_moved' => m[:who].sub('whoever initiated combat', 'initiator') } },],
        [/\A(?<who>unit|foe)'s max(?:imum)? Special cooldown count(?: value)?\z/, ->(m) { { 'max_cooldown' => m[:who] } }],
        [/\A(?:(?<who>unit|foe)'s )?current Special cooldown count(?: value)?\z/, ->(m) { { 'cooldown' => m[:who] || 'unit' } }],
        [/\Adamage dealt to unit\z/, ->(_) { { 'damage_taken' => 'unit' } }],
        # one value per stat of the effect; `those stats` are the ones it changes
        [/\A(?:any )?current (?<kind>bonus|penalty) on each of those stats\z/, ->(m) { { 'each' => m[:kind], 'of' => 'changed' } }],
        [/\A(?:any )?current (?<kind>bonus|penalty) on each of (?<who>unit|foe|target)'s stats\z/, ->(m) { { 'each' => m[:kind], 'of' => m[:who] } }],
        [/\A(?:the )?greater of the Def and Res advantages of unit\z/,
         ->(_) { { 'greatest' => %w[Def Res].map { |name| minus(stat('unit', name), stat('foe', name)) } + [0] } },],
        [/\Agreater of turn number and spaces moved\z/, ->(_) { { 'greatest' => [{ 'turn' => 'number' }, { 'spaces_moved' => 'unit' }] } }],
        [/\Anumber of spaces from start position to end position\z/, ->(_) { { 'spaces_moved' => 'unit' } }],
        [/\Aunit's Special cooldown count(?: value)? at start of combat\z/, ->(_) { { 'cooldown' => 'unit', 'at' => 'start_of_combat' } }],
        [/\A(?:the )?highest total (?<kind>bonuses|penalties) among unit, foe, and (?<area>allies .+)\z/,
         lambda { |m|
           { 'greatest' => [parse("highest total #{m[:kind]} among unit and #{m[:area]}"), parse("total #{m[:kind]} on foe")] }
         },],
        [/\Anearest ally's stat values\z/, ->(_) { { 'ally_stat' => { 'who' => 'nearest_ally' }, 'at' => 'start_of_combat' } }],
        [/\Anumber of foes who have yet to finish their actions\z/, ->(_) { { 'count' => { 'who' => 'foes', 'map' => true, 'yet_to_act' => true } } }],
        # of the four stats, the bonuses received at this moment included
        [/\Ahighest bonus on target ally\z/, ->(_) { { 'highest' => 'bonus', 'of' => 'target_ally' } }],
        [/\Ahighest (?<kind>bonus|penalty) on each stat (?:between|among) (?<area>.+)\z/, ->(m) { among({ 'each' => m[:kind] }, m[:area]) }],
        [/\A(?:any )?current (?<kind>bonus|penalty) on (?<who>unit|foe)'s (?<stat>Atk|Spd|Def|Res)\z/,
         ->(m) { { 'total' => m[:kind], 'of' => [m[:who]], 'stat' => Vocabulary.stats(m[:stat]).first } },],
        [/\Atotal (?<kind>bonuses|penalties) on (?<who>unit and foe|unit|foe)\z/,
         ->(m) { { 'total' => KINDS.fetch(m[:kind]), 'of' => m[:who].split(' and ') } },],
        [/\A(?:the )?highest (?:value of )?total (?<kind>bonuses|penalties) (?:among|between) (?<area>.+)\z/, ->(m) { among({ 'total' => KINDS.fetch(m[:kind]) }, m[:area]) }],
        # the sum of some stats: `highest total Atk+Spd bonuses among unit and allies ...`
        [/\A(?:the )?highest total (?<stats>#{STAT}(?:\+#{STAT})*) (?<kind>bonuses|penalties) among (?<area>.+)\z/o,
         ->(m) { among({ 'total' => KINDS.fetch(m[:kind]), 'stats' => Vocabulary.stats(m[:stats].tr('+', '/')) }, m[:area]) },],
        [/\Atotal (?<kind>bonuses|penalties) on (?<side>ally|foe) with the highest total \k<kind> within (?<n>\d+) spaces\z/,
         ->(m) { among({ 'total' => KINDS.fetch(m[:kind]) }, "#{Targets.plural(m[:side])} within #{m[:n]} spaces of unit") },],
        # what 【Great Talent】 has added to these stats
        [/\A(?:(?<of>unit's or ally|unit|foe)'s )?(?<stat>#{STAT}) ?【Great Talent】\z/o,
         ->(m) { { 'great_talent' => Vocabulary.stats(m[:stat]), 'of' => m[:of]&.sub("unit's or ally", 'unit_or_ally') || 'unit' } },],
        [%r{\A(?:total )?value of (?<stats>#{STAT}(?:(?:/| and )#{STAT})*) ?【Great Talent】\z}o,
         ->(m) { { 'great_talent' => Vocabulary.stats(m[:stats].gsub(' and ', '/')), 'of' => 'unit' } },],
        [/\Avalue of (?<of>unit|foe)'s ?【Great Talent】\z/, ->(m) { { 'great_talent' => 'each', 'of' => m[:of] } }],
        [/\A(?:the )?maximum (?<stat>#{STAT}) ?【Great Talent】 ?among (?<area>.+)\z/o,
         ->(m) { among({ 'great_talent' => Vocabulary.stats(m[:stat]) }, m[:area]) },],
        [/\Amaximum value of ?【Great Talent】 ?among (?<area>.+)\z/, ->(m) { among({ 'great_talent' => 'each' }, m[:area]) }],
        [/\Anumber of times unit has attacked in the current combat\z/, ->(_) { { 'strikes' => 'unit' } }],
        [/\Anumber of times unit has attacked in the current combat, including this one,?\z/,
         ->(_) { { 'sum' => [{ 'strikes' => 'unit' }, 1] } },],
        [/\Anumber of types of ?【?Bonus】? ?effects, excluding stat bonuses, and ?【?Penalty】? ?effects, excluding stat penalties, active on player team and enemy team(?: during combat)?\z/,
         ->(_) { { 'status_types' => %w[bonus penalty] } },],
        [/\A(?<who>unit|foe|ally)'s max HP\z/, ->(m) { { 'max_hp' => m[:who] } }],
        [/\Aunit's max HP before entering battle\z/, ->(_) { { 'max_hp' => 'unit', 'at' => 'start_of_battle' } }],
        [/\A(?:the )?number of ?Bonus effects and Penalty effects active on (?<area>target and foes .+?), excluding stat bonuses and stat penalties\z/,
         ->(m) { { 'sum' => %w[bonus penalty].map { |kind| among({ 'statuses' => kind }, m[:area]) } } },],
        [/\Anumber of (?<weapon>staff) and (?<move>flying) allies on the map, including unit\z/,
         ->(m) { { 'count' => { 'who' => 'allies', 'include' => 'unit', 'map' => true, 'classes' => [m[:weapon], m[:move]] } } },],
        [/\A(?:the )?number of distinct game titles among (?<area>.+)\z/, ->(m) { titles(m[:area]) }],
        [/\A(?:the )?(?:total )?number of ?(?<what>.+)\z/, ->(m) { statuses(m[:what]) || count(m[:what]) }],
      ].freeze
      KINDS = { 'bonuses' => 'bonus', 'penalties' => 'penalty' }.freeze
      EXCLUDED = /,? excluding stat (?:bonuses|penalties)(?: and stat (?:bonuses|penalties))?,?/
      STATUSES = /\A(?:(?<a>Bonus|Penalty) effects(?: and (?<b>Penalty|Bonus) effects)?) (?:active )?on (?<of>unit and foe|unit or ally|unit|foe)\z/

      module_function

      # `number of Penalty effects active on unit + 4, excluding stat penalties`: the exclusion is about the number
      LATE_EXCLUSION = /\A(?<count>number of [^,×+]*?(?:Bonus|Penalty)[^,×+]* active on [a-z ]+?)(?<then> [+×] \d+)(?<excluded>, excluding stat [a-z ]+)(?<rest>, [+×] \d+)?\z/

      def parse(text)
        # `number of allies, × 5 + 10`: the comma is about the first operator only
        text = early_exclusion(text.strip.delete_suffix(',').delete_suffix('.').gsub(/(?<=, × )(\d+) (?=\+ \d+\z)/, '\1, '))
        lesser(text) || operation(text, /, (?<op>[-+×]) /) || operation(text, / (?<op>[-+]) /) || operation(text, / ?(?<op>×) ?/) || share(text) || term(text)
      end

      def early_exclusion(text)
        late = LATE_EXCLUSION.match(text.gsub(/【(Bonus|Penalty)】 ?/, '\1 '))
        late ? "#{late[:count]}#{late[:excluded]},#{late[:then]}#{late[:rest]}" : text
      end

      # `lesser of 50% of unit's max HP or number of foes × 5, + 10`: all that follows `or` is the other amount
      def lesser(text)
        match = /\Alesser of (?<n>\d+)% of unit's max HP or (?<other>.+)\z/.match(text)
        other = match && parse(match[:other])
        { 'least' => [{ 'percent' => match[:n].to_i, 'term' => { 'max_hp' => 'unit' } }, other] } if other
      end

      # `highest total bonuses ... ÷ 2`
      def share(text)
        match = /\A(?<term>.+?) ?÷ ?(?<n>\d+)\z/.match(text)
        term = match && parse(match[:term])
        return unless term

        n = match[:n].to_i
        (100 % n).zero? ? { 'percent' => 100 / n, 'term' => term } : { 'quotient' => [term, n] }
      end

      # The last operator of its kind, outside parentheses, applied to what is on both sides.
      def operation(text, operator)
        last = nil
        Text.each_top_level_match(text, operator) { |match| last = match }
        return unless last

        left = parse(last.pre_match)
        right = parse(last.post_match)
        return unless left && right
        return product(left, right, last.post_match) if last[:op] == '×'

        last[:op] == '-' ? minus(left, right) : flat('sum', left, right)
      end

      # `X × 80%` is a percentage
      def product(left, right, text)
        text.match?(/\A\d+%\z/) ? { 'percent' => right, 'term' => left } : flat('product', left, right)
      end

      def flat(key, left, right)
        nodes = [left, right].flat_map { |node| node.is_a?(Hash) && node.key?(key) ? node[key] : [node] }
        { key => nodes }
      end

      def minus(left, right)
        flat('sum', left, right.is_a?(Integer) ? -right : flat('product', right, -1))
      end

      def term(text)
        TERMS.each do |pattern, builder|
          match = pattern.match(text)
          node = match && builder.call(match)
          return node if node
        end
        nil
      end

      def stat(who, name, start: nil)
        { 'stat' => Vocabulary.stats(name).first, 'of' => who, 'at' => start && 'start_of_combat' }.compact
      end

      def among(node, area)
        target = Targets.parse(area)
        node.merge('among' => target) unless target['who'] == 'text'
      end

      def titles(area)
        target = Targets.parse(area)
        { 'titles' => target } unless target['who'] == 'text'
      end

      def count(text)
        text = text.delete_suffix(', excluding unit')
        text, including = text.split(/, including (?=unit\z|target\z)/)
        target = Targets.parse(text)
        return if target['who'] == 'text'

        { 'count' => including ? target.merge('include' => including) : target }
      end

      # `Bonus effects active on unit and Penalty effects active on foe`, only without the stat bonuses and penalties
      def statuses(text)
        text = text.tr('【】', ' ').squeeze(' ').strip
        return unless text.match?(EXCLUDED)

        parts = text.gsub(EXCLUDED, '').strip.split(/(?<=unit|foe|ally) and (?=(?:Bonus|Penalty) effects active)/).map { |part| STATUSES.match(part) }
        return unless parts.all?

        nodes = parts.flat_map { |match| status_counts(match) }
        nodes.size == 1 ? nodes.first : { 'sum' => nodes }
      end

      def status_counts(match)
        [match[:a], match[:b]].compact.map { |kind| { 'statuses' => kind.downcase, 'of' => match[:of].tr(' ', '_').split('_and_') } }
      end
    end
  end
end
