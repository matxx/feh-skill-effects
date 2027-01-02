# frozen_string_literal: true

module FehDataBuilder
  module Description
    # The wordings of book 5, written like those of the later books. They are read first.
    module Expressions
      STATS = Vocabulary::STATS
      KEYWORD = Vocabulary::KEYWORD
      ALL_STATS = 'Atk/Spd/Def/Res'
      THREE = '3 rows or 3 columns centered on unit'
      NO_STACK = '(?<note>\(only highest value applied; does not stack\))'
      CHARGE = 'Special cooldown charge \+1'
      ANY_FIRST_COMBAT = "it is unit's first combat initiated by unit or first combat initiated by foe that turn"

      # --- moments and conditions
      CONDITIONS = [
        [/During unit's first combat in enemy phase, if foe initiates combat, (?<effects>[^.]+)/,
         "If it is unit's first combat initiated by foe that turn, \\k<effects> during combat",],
        [/During unit's first combat in player phase or enemy phase, at start of combat, if (?<hp>unit's HP ≥ \d+%) while transformed, (?<effects>[^.]+)/,
         "At start of combat, if #{ANY_FIRST_COMBAT}, and if \\k<hp>, and if unit is transformed, \\k<effects> during combat",],
        [/(?<=if )(?<hp>unit's HP ≥ \d+%) while transformed, /, '\k<hp>, and if unit is transformed, '],
        [/if unit initiates combat while transformed, /, 'if unit initiates combat, and if unit is transformed, '],
        [/If unit is not adjacent to an ally and unit initiates combat while transformed, /,
         'If unit is not adjacent to an ally, and if unit initiates combat, and if unit is transformed, ',],
        [/At the start of turn (?<a>\d) and start of turn (?<b>\d), /, 'At start of turn, if it is turn \k<a> or turn \k<b>, '],
        [/At the start of turns (?<a>\d) and (?<b>\d), /, 'At start of turn, if it is turn \k<a> or turn \k<b>, '],
        [/, neutralizes (?<bonuses>foe's bonuses to #{STATS} \([^)]*\)) on odd-numbered turns, and neutralizes (?<penalties>unit's penalties to #{STATS}) on even-numbered turns/o,
         ', and also, if it is an odd-numbered turn, neutralizes \k<bonuses>, and also, if it is an even-numbered turn, neutralizes \k<penalties>',],
        [/ during combat, and then, (?=if unit's \w+ > foe's \w+, deals damage)/, ' during combat, and also, '],
        [/if unit's Atk > foe's Def during combat and unit cannot make a follow-up attack, (?<deals>deals damage = \d+% of unit's Atk minus foe's Def)/,
         "if unit's Atk > foe's Def, and if unit cannot make a follow-up attack, \\k<deals> during combat",],
        [/if unit initiates combat, unit's Spd > foe's Spd, and unit has weapon-triangle advantage, /,
         "if unit initiates combat, and if unit's Spd > foe's Spd, and if unit has weapon-triangle advantage, ",],
        [/\bIf (?<weapons>(?:sword|magic), [a-z, ]+?) foe initiates combat, /, 'If foe initiates combat, and if foe uses \k<weapons>, '],
        [/If (?<hp>unit's HP ≥ \d+%) in combat against an? (?<weapon>[a-z ]+) foe, /, 'At start of combat, if \k<hp>, and if foe uses \k<weapon>, '],
        [/if unit initiates combat or foe initiates combat and uses magic or staff, (?<reduces>reduces damage from foe's first attack by \d+% and unit's next attack deals damage = total damage reduced) \(/,
         "if unit initiates combat, or if foe initiates combat and foe uses magic or staff, \\k<reduces> from foe's first attack (",],
        [/if foe is colorless and uses (?<weapons>bow, dagger, magic, or staff), grants weapon-triangle advantage to unit and inflicts weapon-triangle disadvantage on foe/,
         'if foe uses \k<weapons>, grants weapon-triangle advantage against colorless foes',],
        [/if unit initiates combat and unit or an ally has already entered combat during the same phase, /,
         'if unit initiates combat, and if number of combats this phase ≥ 1, ',],
        [/if unit initiates combat or if foe's range = 2, /, "if unit initiates combat or foe's Range = 2, "],
        [/(?<first>(?<if>If unit initiates combat or is within 2 spaces of an ally), grants #{STATS}\+\d+) to unit, and also, if ?【Bonus】 ?or ?【Penalty】 ?is active on unit, (?<deals>deals damage = (?<share>\d+% of foe's Def)), and also, if unit deals damage to foe during combat, restores HP to unit = \k<share>/o,
         '\k<first> to unit during combat. \k<if>, and if 【Bonus】 is active on unit or 【Penalty】 is active on unit, \k<deals> during combat. ' \
         '\k<if>, and if 【Bonus】 is active on unit or 【Penalty】 is active on unit, and if unit deals damage to foe during combat, restores HP to unit = \k<share>',],
      ].freeze

      # --- the units concerned
      GROUPS = [
        [/(?<=, grants )target ?【Bonus Doubler】 ?and target can move 1 extra space\. \(That turn only\. Does not stack\. No effect on cavalry allies with Range = 2\.\)/,
         '【Bonus Doubler】 and "unit can move 1 extra space" to target ally other than cavalry with Range = 2. (That turn only. Does not stack.)',],
        [/(?<grants>grants ?【Treachery】) ?and Canto 1 to (?<who>unit and magic and staff allies within \d spaces of unit)/,
         '\k<grants> and 【Canto (1)】 to \k<who>',],
        [/Grants (?<charge>#{CHARGE} per foe's attack) to allies within (?<n>\d) spaces during their combat\./o,
         'For allies within \k<n> spaces of unit, grants \k<charge> during combat.',],
        [/Grants (?<charge>#{CHARGE}) per attack to support partners within (?<n>\d) spaces\./o,
         'For support partners within \k<n> spaces of unit, grants \k<charge> to ally per attack during combat.',],
        [/Inflicts (?<stats>#{STATS}-\d+) on foes within #{THREE} and neutralizes those foes' bonuses during combat/o,
         "For foes within #{THREE}, inflicts \\k<stats> on foe and neutralizes foe's bonuses during combat",],
        [/(?<=, )after combat, grants another action to ally with the highest HP within (?<n>\d) spaces \(excluding unit\) that has already acted\. \(Once per turn\.\) (?<notes>\((?:[^()])*\)) If an ally is granted an additional action this way, inflicts "restricts movement to 1 space" on that ally \(and their Pair Up cohort\)/,
         'after combat, grants another action to the one ally with the highest HP among allies within \k<n> spaces of unit who have already acted and ' \
         'inflicts "restricts movement to 1 space" on the one ally with the highest HP among allies within \k<n> spaces of unit who have already acted (once per turn). \k<notes>',],
        [/grants unit (?<stats>#{STATS}\+\d+) for 1 turn and grants (?<who>allies within \d spaces of unit) (?<theirs>#{STATS}\+\d+) for 1 turn/o,
         'grants \k<stats> to unit for 1 turn and grants \k<theirs> to \k<who> for 1 turn',],
        [/to any magic allies within two spaces of unit \(including unit\) that has their (?<max>Special cooldown count at its maximum value)/,
         'to unit and magic allies within 2 spaces of unit with \k<max>',],
        [/Grants (?<stats>#{STATS}\+\d+) to any ally in cardinal directions of unit during that ally's combat/o,
         'For allies in cardinal directions of unit, grants \k<stats> to ally during combat',],
        [/Inflicts (?<stats>#{STATS}-\d+) on any foe within (?<n>\d) spaces during combat/o, 'Inflicts \k<stats> on foes within \k<n> spaces of unit during combat'],
        [/if ?【Penalty】 ?is active on any allies within (?<n>\d) spaces of unit \(excluding unit\), grants (?<stats>#{STATS}\+\d+) to ally with the lowest HP among them for 1 turn and neutralizes any ?【Penalty】 ?on that ally \(excluding penalties inflicted at start of turn\)\. \(If ?【Penalty】 ?is not active on any ally within \d spaces of unit, targets ally with the lowest HP among them instead\.\)/o,
         ->(m) { weakest_ally(m) },],
        [/If the number of Mythic Hero allies on team ≤ (?<n>\d) \(including unit\), grants (?<stats>#{STATS}\+X) \(X = turn number \+ (?<plus>\d); max (?<max>\d)\) and "reduces damage from attacks (?<note>\(excluding area-of-effect Specials\)) by (?<percent>\d+)%" to Mythic Hero allies \(excluding unit\) during their combat/o,
         "For Mythic Hero allies on the map, if the skill owner's team has ≤ \\k<n> Mythic Heroes, grants \\k<stats> to ally and reduces damage from foe's attacks by \\k<percent>% " \
         'during combat (X = turn number + \k<plus>; max \k<max>; excluding area-of-effect Specials)',],
        [/Grants (?<stats>#{STATS}\+\d+) and (?<charge>#{CHARGE}) #{NO_STACK} per attack to allies within #{THREE} during their combat/o,
         "For allies within #{THREE}, grants \\k<stats> to ally and grants \\k<charge> to ally per attack during combat \\k<note>",],
        [/If there is a Mythic Hero ally on your team \(excluding unit\), or if there is an ally within #{THREE}, (?<grants>grants #{STATS}\+\d+ to unit), reduces damage from attacks during combat by (?<n>\d+)% (?<aoe>\([^)]*\)), and grants (?<charge>#{CHARGE}) to unit per attack during combat/o,
         "If there are 1 or more Mythic Hero allies on the map or there is an ally within #{THREE}, \\k<grants>, reduces damage from foe's attacks by \\k<n>% \\k<aoe>, " \
         'and grants \k<charge> to unit per attack during combat',],
        [/if support partner is on player team, targets support partner; if support partner is not on player team, targets (?=ally with the highest)/,
         'if support partner is on player team, targets any support partner; otherwise, targets ',],
        [/(?<=neutralizes foe's bonuses during combat, and restores )(?<n>\d+) HP after their combat/, '\k<n> HP to ally after combat'],
        [/Grants (?<stats>#{STATS}\+\d+) and (?<charge>#{CHARGE}) to unit per attack #{NO_STACK}, and grants (?=Special cooldown count)/o,
         'Grants \k<stats> to unit, grants \k<charge> to unit per attack \k<note>, and grants ',],
        [/Grants (?<stats>#{STATS}\+\d+) and (?<charge>#{CHARGE}) per attack to (?<who>allies within \d spaces of unit) #{NO_STACK}, and grants (?<count>Special cooldown count-\d) to those allies before their first attack during their combat/o,
         "For \\k<who>, grants \\k<stats> to ally, grants \\k<charge> to ally per attack \\k<note>, and grants \\k<count> to ally before ally's first attack during combat",],
        [/At start of turns 1 through 5, inflicts (?<what>#{STATS}-\d+ and ?【Gravity】) ?on foe on the enemy team with the lowest specified stat \(see below\)\./o,
         ->(m) { by_turn(m) },],
      ].freeze

      # --- the effects
      EFFECTS = [
        [/(?<=, and also, )if foe has #{STATS} bonus(?:es)?, grants bonus to unit's (?<stats>#{STATS}) and inflicts penalty on foe's \k<stats> during combat = current bonus on (?:each of )?foe's \k<stats>/o,
         "grants bonus to unit's \\k<stats> = current bonus on each of foe's stats and inflicts penalty on foe's \\k<stats> = current bonus on each of foe's stats during combat",],
        [/(?<deals>deals damage = \d+% of difference between stats)\. \(Maximum bonus of \+(?<max>\d+) damage\.\)/, '\k<deals> (max \k<max>).'],
        [/(?<bonus>bonus to \S+ = \d+% of difference between stats)\. \(Maximum bonus of \+(?<max>\d+) to each stat\.\)/, '\k<bonus> (max \k<max>).'],
        [/(?<deals>deals damage = \d+% of difference between stats)\. \(Maximum bonus of \+(?<max>\d+) damage\. (?<phantom>Combos with Phantom Spd\.)\)/,
         '\k<deals> (max \k<max>). (\k<phantom>)',],
        [/(?<boost>boosts (?:Special )?damage by )(?<a>\d+)%(?<of> of (?:unit|foe)'s Atk)(?<when> when Special triggers)?\.\s+If in combat against a dragon foe or beast foe, boosts (?:Special )?damage by (?<b>\d+)% instead of \k<a>%/i,
         '\k<boost>X%\k<of>\k<when> (if foe is dragon or beast, X = \k<b>; otherwise, X = \k<a>)',],
        [/inflicts (?<stats>#{STATS}-\d+) on foe during combat and unit and foe both cannot make a follow-up attack/o,
         'inflicts \k<stats> on foe, unit cannot make a follow-up attack, and foe cannot make a follow-up attack during combat',],
        [/restores 99 HP \(neutralizes the effects of ?【Deep Wounds】 ?and will/, 'neutralizes 【Deep Wounds】 and restores 99 HP (will'],
        [/Unit's next attack deals damage = total damage reduced \(by any source, including other skills\) when Special triggers\. Resets at end of combat\./,
         "Unit's next attack after its Special deals damage = damage reduced by that Special. Resets at end of combat.",],
        [%r{grants Atk/Spd\+6 and (?<stats>#{ALL_STATS}) during combat = (?<n>\d+)% of total bonuses on unit and foe \(max: \+(?<max>\d+)\)}o,
         "grants Atk/Spd+6 to unit and grants bonus to unit's \\k<stats> = \\k<n>% of total bonuses on unit and foe (max \\k<max>) during combat",],
        [/(?<guard>reduces the percentage of foe's non-Special "reduce damage by X%" skills by 50%), but after combat, if unit attacked, (?<hurt>deals \d+ damage to nearest ally)/,
         '\k<guard> during combat. After combat, if unit is within 3 spaces of an ally, and if unit attacked, \k<hurt>',],
        [/grants (?<stats>#{ALL_STATS})\+(?<n>\d) and bonus to \k<stats> during combat = current bonus on each of unit's stats for 1 turn/o,
         "grants \\k<stats>+\\k<n> to unit and grants bonus to unit's \\k<stats> = current bonus on each of unit's stats during combat",],
        [/on foe during combat, and also neutralizes penalties to unit's (?<stats>#{STATS}) and bonuses to foe's \k<stats> (?<note>\([^)]*\))/o,
         "on foe, neutralizes unit's penalties to \\k<stats>, and neutralizes foe's bonuses to \\k<stats> \\k<note>",],
        [/neutralizes penalties to unit's (?<stats>#{STATS}) and effects that inflict (?<charge>"Special cooldown charge -X") on unit/o,
         "neutralizes unit's penalties to \\k<stats> and neutralizes effects that inflict \\k<charge> on unit",],
        [/(?<if>If unit has Bonuses or Penalties active), (?<deals>deals damage = [^.,]+), (?<heals>restores HP to unit = [^.,]+) when unit deals damage, and (?<rest>[^.]+)/,
         '\k<if>, \k<deals> and \k<rest>. \k<if>, and if unit deals damage to foe during combat, \k<heals>',],
        [/grants unit (?=#{CHARGE} per unit's attack)/o, 'grants '],
      ].freeze

      # --- the tiers
      TIERS = [
        [/(?<if>If unit initiates combat or is within 2 spaces of an ally), (?<stats>grants #{STATS}\+\d+) during combat, and also grants effects based on the total value of bonuses on the 3 allies with the highest bonus totals:\s+If ≥ 10, (?<a>[^.]+)\.\s+If ≥ 25, (?<b>grants an additional [^.]+?) during combat, and also, (?<heal>[^.]+)\.(?<note> \([^)]*\))?\s+If ≥ 60, if foe initiates combat, (?<c>[^.]+)/o,
         ->(m) { by_bonuses(m) },],
        [/The following effects will occur based on the (?<count>number of allies within #{THREE}):\s+If ≥ 1 ally, (?<inflicts>inflicts #{STATS}-X on foe during combat) \(X = number of allies in the area × (?<n>\d); max -(?<max>\d)\)\.\s+If ≥ 3 allies, foe cannot make a follow-up attack\. \(If unit is within 2 spaces of a structure that a foe can destroy, the number of allies in the area is treated as 3\.\)/o,
         ->(m) { by_allies(m) },],
      ].freeze

      EFFECT_GRAMMAR = [
        [/\Arestores HP to unit = (?<expr>.+)\z/i, ->(m) { { 'type' => 'heal', 'value' => Values.parse(m[:expr]), 'target' => { 'who' => 'unit' } } }],
      ].freeze

      CONDITION_GRAMMAR = [
        [/\Ait is turn (?<a>\d) or turn (?<b>\d)\z/,
         ->(m) { { 'any' => [m[:a], m[:b]].map { |n| { 'type' => 'turn', 'op' => '=', 'value' => n.to_i } } } },],
        [/\Atotal bonuses on unit and foe (?<op>[≤≥]) (?<n>\d+)\z/,
         lambda { |m|
           expr = 'total bonuses on unit and foe'
           { 'type' => 'count_compare', 'expr' => expr, 'formula' => Formula.parse(expr), 'op' => m[:op], 'value' => m[:n].to_i }
         },],
        [/\Athe skill owner's team has ≤ (?<n>\d) Mythic Heroes\z/,
         ->(m) { Conditions.count_compare('Mythic Hero allies on the map, including unit', '≤', m[:n]).merge('who' => 'owner') },],
        [/\A(?<who>unit|foe) has Bonuses or Penalties active\z/,
         ->(m) { { 'any' => %w[Bonus Penalty].map { |status| { 'type' => 'status_active', 'who' => m[:who], 'status' => status } } } },],
        [/\Aunit is within (?<n>\d) spaces of a certain target ally\z/,
         ->(m) { { 'type' => 'near_target', 'within' => m[:n].to_i, 'target' => { 'who' => 'text', 'text' => 'certain target ally' } } },],
        [/\Aunit is within (?<n>\d) spaces of a structure that a foe can destroy\z/, ->(m) { { 'type' => 'near_structure', 'who' => 'unit', 'within' => m[:n].to_i } }],
      ].freeze

      TARGET_GRAMMAR = [
        [/\Atarget ally other than cavalry with Range = 2\z/, ->(_) { { 'who' => 'target_ally', 'without_ranged_cavalry' => true } }],
        [/\Aunit and magic and staff allies within (?<n>\d) spaces of unit\z/,
         ->(m) { { 'who' => 'allies', 'include' => 'unit', 'within' => m[:n].to_i, 'weapons' => %w[magic staff] } },],
        [/\Aunit and magic allies within (?<n>\d) spaces of unit with Special cooldown count at its maximum value\z/,
         ->(m) { { 'who' => 'allies', 'include' => 'unit', 'within' => m[:n].to_i, 'weapons' => ['magic'], 'cooldown_from_max' => 0 } },],
        [/\Athe ally with the lowest HP within (?<n>\d) spaces of unit, first among those with 【Penalty】\z/,
         ->(m) { { 'who' => 'allies', 'within' => m[:n].to_i, 'lowest' => ['hp'], 'first_with' => 'Penalty' } },],
        [/\AMythic Hero allies on the map\z/, ->(_) { { 'who' => 'allies', 'map' => true, 'mythic' => true } }],
        [/\Aall foes with the lowest (?<stat>\w+)\z/, ->(m) { { 'who' => 'foes', 'map' => true, 'lowest' => Vocabulary.stats(m[:stat]) } }],
      ].freeze

      TABLES = [CONDITIONS, GROUPS, EFFECTS, TIERS].freeze

      module_function

      def normalize(text)
        TABLES.reduce(text) { |result, table| Phrasings.rewrite(result, table) }
      end

      def weakest_ally(match)
        ally = "the ally with the lowest HP within #{match[:n]} spaces of unit, first among those with 【Penalty】"
        "grants #{match[:stats]} to #{ally} for 1 turn and neutralizes any 【Penalty】 on #{ally} " \
          '(excluding penalties inflicted at start of the same turn)'
      end

      # `Specified stats: Turn 1 = HP, Turn 2 = Atk, ...`, in the next paragraph: one sentence for each turn
      def by_turn(match)
        %w[HP Atk Spd Def Res].map.with_index(1) do |stat, turn|
          "At start of turn, if it is turn #{turn}, inflicts #{match[:what]} on all foes with the lowest #{stat} through their next actions."
        end.join(' ')
      end

      def by_bonuses(match)
        tier = ->(n) { "#{match[:if]}, and if the total value of bonuses on the 3 allies with the highest bonus totals ≥ #{n}" }
        "#{match[:if]}, #{match[:stats]} to unit during combat. #{tier.call(10)}, #{match[:a]}. " \
          "#{tier.call(25)}, #{match[:b]} to unit during combat. #{tier.call(25)}, and #{match[:heal]}#{match[:note]}. " \
          "#{tier.call(60)}, and if foe initiates combat, #{match[:c]}"
      end

      # Breakable structures count as allies: `min 3` near one of them.
      def by_allies(match)
        near = 'unit is within 2 spaces of a structure that a foe can destroy'
        value = "X = #{match[:count]} × #{match[:n]}; max #{match[:max]}; if #{near}, value is treated as #{match[:max]}"
        "#{match[:inflicts].sub(/\A./, &:upcase)} (#{value}). If #{match[:count]} ≥ 3 or #{near}, foe cannot make a follow-up attack during combat."
      end
    end
  end
end
