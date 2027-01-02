# frozen_string_literal: true

module FehDataBuilder
  module Description
    # The turns of phrase of the refined weapons, written like the other skills.
    #
    # Read after the other wordings: only what they left is changed here.
    module Refines
      STATS = Vocabulary::STATS
      STAT = '(?:Atk|Spd|Def|Res)'
      KEYWORD = Vocabulary::KEYWORD
      THREE = '3 rows or 3 columns centered on unit'
      ALL = 'Atk/Spd/Def/Res'
      PER_ATTACK = 'Special cooldown charge \+1'
      PIERCE = "reduces the percentage of foe's non-Special \"reduce damage by X%\" skills by"
      NOT_AREA = '\(excluding area-of-effect Specials\)'
      # what is told about `those foes` => the same about each `foe`
      THOSE_FOES = {
        /neutralizes those foe(?:s'|'s) bonuses/ => "neutralizes foe's bonuses",
        /those foes cannot make/ => 'foe cannot make',
        /those foes suffer guaranteed follow-up attacks/ => 'foe suffers a guaranteed follow-up attack',
        /on those foes per attack/ => 'on foe per attack',
        / during combat(?=,)/ => '',
      }.freeze

      WORDINGS = [
        # one clause for the combat, one for after it
        [/, but after combat, if unit attacked, /, ', and also, after combat, if unit attacked, '],
        [/(?<=% )at the start of combat/, 'at start of combat'],
        [/(?<=Def or Res),"/, '",'],
        [/(?<=Def or Res)\."/, '".'],
        [/(?<=effective against dragons),"/, '",'],
        [/(?<=area-of-) (?=effect)/, ''],
        [/(?<=Effective against flying )units/, 'foes'],
        # the scope goes to the end of the list
        [/(?<gives>grants #{STATS}\+\d+) to unit during combat and #{PER_ATTACK} (?<per>to unit per attack|per unit's attack)/o,
         '\k<gives> to unit during combat, and grants Special cooldown charge +1 \k<per> during combat',],
        [/(?<gives>grants #{STATS}\+\d+) during combat and #{PER_ATTACK} per attack during combat/o,
         '\k<gives> to unit during combat, and grants Special cooldown charge +1 to unit per attack during combat',],
        [/(?<=on foe) during combat and also (?<charge>inflicts Special cooldown charge -1 on foe per attack)/, ' and \k<charge> during combat'],
        [/(?<=#{STAT}\+\d) during combat to unit(?= and inflicts)/o, ' to unit'],
        [/(?<=to unit during combat), (?<heals>when unit deals damage to foe during combat, restores \d+ HP to unit(?: \([^)]*\))?), (?<rest>reduces damage [^.]+)\./,
         ', \k<rest>, and also, \k<heals>.',],
        [/(?<=grants )(?<stats>#{STATS}\+\d+) and (?<count>Special cooldown count-\d to unit before)/io, '\k<stats> to unit and grants \k<count>'],
        # amounts
        [/(?<= before combat)\. \(Maximum penalty of -(?<max>\d), minimum of 0\.\)/, ' (max \k<max>).'],
        [/(?<=difference between stats \()max \+(?<max>\d+) damage(?=\))/, 'max \k<max>'],
        [/(?<=allies within 3 spaces × 2)\. Maximum bonus of \+(?<max>\d+) to Atk\./, '; max \k<max>'],
        [%r{(?<=highest total )bonuses to (?<a>#{STAT})/(?<b>#{STAT})(?= among)}o, '\k<a>+\k<b> bonuses'],
        [%r{(?<=highest total )(?<a>#{STAT})/(?<b>#{STAT})(?= bonuses among)}o, '\k<a>+\k<b>'],
        [/2 × total penalties on the foe within (?<n>\d) spaces of target, including target, who has the highest total penalties/,
         'highest total penalties among target and foes within \k<n> spaces of target × 2',],
        [/\(calculates X based on number of allies adjacent to unit: (?<cases>if 0 allies, [^)]+)\)/,
         lambda { |m|
           cases = m[:cases].scan(/(\d) all(?:y|ies), X = (\d+)/).map { |n, x| "if number of allies adjacent to unit = #{n}, X = #{x}" }
           "(#{cases.join('; ')}; otherwise, X = #{m[:cases][/\d+\z/]})"
         },],
        [/Grants (?<stats>#{STATS}\+\d) and "(?<pierce>reduces the percentage of foe's non-Special) '(?<what>reduce damage by X%)' (?<rest>skills by \d+%) \([^)]*\)" to (?<who>allies within \d spaces of unit) during their combat/o,
         'For \k<who>, grants \k<stats> to ally and \k<pierce> "\k<what>" \k<rest> during combat',],
        [/(?<=active on unit) × (?<n>\d) \(excluding stat bonuses and stat penalties\)/, ', excluding stat bonuses and stat penalties, × \k<n>'],
        [/by percentage = total bonuses on unit and penalties on foe × 3/, 'by percentage = total bonuses on unit + total penalties on foe, × 3'],
        # bonuses and penalties
        [/neutralizes bonuses (?:to|on) foe's (?<stats>#{STATS})/o, "neutralizes foe's bonuses to \\k<stats>"],
        [/neutralizes bonuses on foe\b(?!')/, "neutralizes foe's bonuses"],
        [/neutralizes penalties to (?<stats>#{STATS}) on unit/o, "neutralizes unit's penalties to \\k<stats>"],
        [/neutralizes unit's penalties to (?<a>#{STATS}) and foe's bonuses to (?<b>#{STATS})/o,
         "neutralizes unit's penalties to \\k<a>, neutralizes foe's bonuses to \\k<b>",],
        [/\bNeutralizes foes' bonuses/, "Neutralizes foe's bonuses"],
        [/Neutralizes (?<weapons>bow, dagger, magic, or staff) foe's bonuses/, "If foe uses \\k<weapons>, neutralizes foe's bonuses"],
        [/Neutralizes penalties to (?<stats>#{STATS}) on allies within #{THREE} during their combat/o,
         "For allies within #{THREE}, neutralizes ally's penalties to \\k<stats> during combat",],
        [/Grants (?<stats>#{STATS}\+\d) and neutralizes penalties to allies within (?<n>\d) spaces of unit during combat/o,
         "For allies within \\k<n> spaces of unit, grants \\k<stats> to ally and neutralizes ally's penalties during combat",],
        [/If allies are within (?<area>7 rows and 7 columns centered on unit), unit neutralizes foe's bonuses to Atk(?<why> \([^)]*\))? during combat\. Allies within \k<area> gain "[^"]+" during combat/,
         "If an ally is within \\k<area>, neutralizes foe's bonuses to Atk during combat. " \
         "For allies within \\k<area>, neutralizes foe's bonuses to Atk during combat",],
        [/grants (?<stats>#{STATS}) = (?=\d+% of highest total bonuses)/o, "grants bonus to unit's \\k<stats> = "],
        [/during combat and also grants bonus to (?<stats>#{STATS}) to unit during combat = (?<n>\d+)% of difference between stats at start of combat \(min: 0, max: (?<max>\d)\)/o,
         "and grants bonus to unit's \\k<stats> = \\k<n>% of difference between Res stats at start of combat (max \\k<max>) during combat",],
        [/to unit during combat and bonus to (?<stats>#{STATS}) during combat = (?<expr>current penalty on each of )those stats × 2\. \(Example: [^)]*\) Calculates each stat bonus independently/o,
         "to unit and grants bonus to unit's \\k<stats> = \\k<expr>unit's stats × 2 during combat",],
        [/inflicts a penalty on foe's (?<stats>#{STATS}) and grants a bonus to (?<who>unit's or ally's|foe's combat target's) (?<those>#{STATS})(?: during combat)? = current bonus on each of (?:that )?foe's stats(?: during combat)?/o,
         lambda { |m|
           "inflicts penalty on foe's #{m[:stats]} = current bonus on each of foe's stats and grants bonus to " \
             "#{m[:who].sub("foe's combat", 'combat').sub("unit's or", 'unit or')} #{m[:stats]} = current bonus on each of foe's stats during combat"
         },],
        [/reduces foe's Atk during combat by X% of foe's Atk at start of combat/, "inflicts penalty on foe's Atk during combat = X% of foe's Atk at start of combat"],
        # follow-ups and Special charge
        [/(?<=neutralizes effects that prevent unit's follow-up attacks) or (?=inflict "Special)/, ' and neutralizes effects that '],
        [/(?<=follow-up attacks),? and (?=effects that inflict "Special)/, ', and neutralizes '],
        [/(?<=effects that guarantee foe's follow-up attacks), (?=effects that prevent)/, ' and '],
        [/(?<=charge -X" on )ally during their combat/, 'unit or ally during combat'],
        [/(?<=, )makes a guaranteed follow-up attack/, 'unit or ally makes a guaranteed follow-up attack'],
        [/grants Special cooldown count-1 before first attack/, "grants Special cooldown count-1 to unit or ally before unit's or ally's first attack"],
        [/(?<=For allies within #{THREE}, grants )(?<stats>#{STATS}\+\d) to those allies during their combat, and also, if those allies' (?<rest>[^.]+?)those allies' follow-up attacks during their combat/o,
         "\\k<stats> to ally during combat, and also, if ally's \\k<rest>ally's follow-up attacks during combat",],
        # damage
        [/(?<=excluding area-of-effect); (?=Specials)/, ' '],
        [/(?<=reduces damage from )magic (?=foe's first attack)/, ''],
        [/reduces damage from foe's attacks by (?<value>\d+% of unit's Res) during combat \(including area-of-effect Specials, excluding Røkkr area-of-effect Specials\)/,
         'reduces damage from attacks during combat and from area-of-effect Specials (excluding Røkkr area-of-effect Specials) by \k<value>',],
        [/reduces damage foe's first attack during combat by (?<n>\d+%)/, "reduces damage from foe's first attack by \\k<n> during combat"],
        [/(?<=triggers )foe Special/, "foe's Special"],
        [/when Special triggers, deals additional damage = (?<n>\d+)% of unit's Spd/, "when Special triggers, boosts damage by \\k<n>% of unit's Spd"],
        [/(?<if>if it is unit's first combat [^,]+? that turn), #{PIERCE} (?<a>\d+)% during combat, otherwise, by (?<b>\d+)%/o,
         "\\k<if>, #{PIERCE} \\k<a>% during combat, and also, if it is not unit's first combat initiated by either side that turn, #{PIERCE} \\k<b>%",],
        [/if Special triggers #{NOT_AREA}, disables foe's non-Special skills that "reduce damage by X%"/o,
         "when unit's or ally's Special triggers, neutralizes foe's \"reduces damage by X%\" effects from foe's non-Special skills",],
        [/(?<=, and )during combat (?<what>neutralizes effects that [^,.]+)/, '\k<what> during combat'],
        [/(?<=if unit) also (?=deals damage to foe using a Special)/, ' '],
        # who
        [/For allies within (?<n>\d) spaces of unit, (?<what>grants #{STATS}\+\d) to ally during that ally's combat and restores (?<hp>\d+) HP to ally after that ally's combat/o,
         'For allies within \k<n> spaces of unit, \k<what> to ally during combat. For allies within \k<n> spaces of unit, restores \k<hp> HP to ally after combat',],
        [/(?<=For allies within )(?<area>#{THREE}), restores (?<n>\d+) HP after their combat/o, '\k<area>, restores \k<n> HP to ally after combat'],
        [/If any ally is within (?<n>\d) spaces of unit, (?<what>grants #{STATS}\+\d) to those allies and (?<charge>inflicts Special cooldown charge -1) on their foes per attack/o,
         'For allies within \k<n> spaces of unit, \k<what> to ally and \k<charge> on foe per attack',],
        [/(?<=restores )(?<n>\d+) HP to both/, '\k<n> HP to unit and target ally'],
        [/(?<=to )unit, target or targeting ally, and allies within (?<n>\d) spaces of unit and that ally after movement/,
         'unit, target ally, and allies within \k<n> spaces of unit and target ally',],
        [/(?<=to unit and allies in cardinal directions)(?=\.)/, ' of unit'],
        [/closest foes within (?<n>\d) spaces and any foe within/, 'closest foes within \k<n> spaces of unit and any foe within'],
        [/(?<=to unit and) target allies(?= for 1 turn \(if support partner)/, ' certain target ally'],
        [/(?<=\bunit) and ally with the highest (?<stats>Atk(?:\+Spd total)?)(?: \(excluding unit\))?(?=\.| for 1 turn)/, ' and the ally with the highest \k<stats>'],
        [/For certain target allies within (?<n>\d) spaces of unit, grants (?<stats>#{STATS}\+\d), #{PER_ATTACK} per attack (?<once>\([^)]*\)), and Special cooldown count-2 before foe's first attack/o,
         'For certain target allies within \k<n> spaces of unit, grants \k<stats> to ally, grants Special cooldown charge +1 to ally per attack \k<once>, ' \
         "and grants Special cooldown count-2 to ally before foe's first attack",],
        [/inflicts status on (?<foes>foes within 3 columns centered on target) preventing counterattacks/, 'inflicts status preventing counterattacks on \k<foes>'],
        [/any 【?Penalty】? ?that takes effect on unit or those allies at this time/, 'any 【Penalty】 on unit and allies within 2 spaces of unit'],
        [/Unit cannot be inflicted with any ?【Penalty】/, 'Unit is immune to 【Penalty】'],
        # when
        [/, or after start-of-turn effects trigger on enemy phase/, ', and after start-of-turn effects trigger on enemy phase'],
        [/For (?<who>unit and allies within #{THREE}), at start of turn and after combat, grants Special cooldown count-1/o,
         'At start of turn, grants Special cooldown count-1 to \k<who>. For \k<who>, grants Special cooldown count-1 to unit or ally after combat',],
        [/For (?<who>unit and certain target ally), at start of player phase or enemy phase, (?<a>grants [^.]+?) for 1 turn, and also, (?<if>if at least one ally has been defeated), (?<b>grants [^.]+?) for 1 turn/,
         'At start of player phase or enemy phase, \k<a> to \k<who> for 1 turn. At start of player phase or enemy phase, \k<if>, \k<b> to \k<who> for 1 turn',],
        [/ for 1 turn, and for unit and any support-partner, magic, or staff allies within 2 spaces of unit, if Special cooldown count is at its maximum value, grants Special cooldown count-2; if Special cooldown count is at its maximum value - 1, grants Special cooldown count-1/,
         lambda { |_|
           counts = { 2 => '', 1 => ' - 1' }.map do |n, minus|
             "At start of turn, grants Special cooldown count-#{n} to unit and support partner, magic, or staff allies within 2 spaces of unit " \
               "with Special cooldown count at its maximum value#{minus}"
           end
           " for 1 turn. #{counts.join('. ')}"
         },],
        [/(?<=Inflicts )(?<stats>#{STATS}-\d) on foes(?=, foe cannot)/o, '\k<stats> on foe'],
        [/ for 1 turn \(bonus granted to unit even if no allies are within 2 spaces\.\)/, ' for 1 turn.'],
        [/grants the following status to unit for 1 turn and (?<hurt>deals 1 damage to unit):\s+(?<status>"[^"]+?)\."/, 'grants \k<status>" to unit for 1 turn and \k<hurt>.'],
        # conditions
        [/(?<=foe )in combat is (?=(?:not )?in a cardinal direction)/, 'is '],
        [/If unit or an ally has already entered combat during the same phase or unit's Spd > foe's Spd, if unit initiates combat, /,
         "If unit initiates combat, and if number of combats this phase ≥ 1 or unit's Spd > foe's Spd, ",],
        [/(?<=if )any (?<a>【Bonus】 ?is active on unit or )any (?=【Penalty】)/i, '\k<a>'],
        [/(?<=【Bonus】) ?effect (?=is active on unit)/, ' '],
        [/If foe has no skills with "effective against dragons",/, 'If foe is not effective against dragons,'],
        [/if a negative status effect is active on unit at start of combat/, 'if 【Penalty】 is active on unit'],
        [/(?<=If )an ally is within (?<n>\d) spaces of unit/, 'unit is within \k<n> spaces of an ally'],
        [/(?<=if )an ally is in a cardinal direction from unit/i, 'number of allies in cardinal directions of unit ≥ 1'],
        [/if (?<a>foe's HP ≥ 75%) or (?<b>unit is within 3 spaces of an ally), (?<grants>[^.]+?), and also, if both conditions are met/,
         'if \k<a> or \k<b>, \k<grants>, and also, if \k<a> and \k<b>',],
        [/if foe is colorless, grants weapon-triangle advantage to unit and inflicts weapon-triangle disadvantage on foe/,
         'if foe is colorless, grants weapon-triangle advantage against colorless foes and inflicts weapon-triangle disadvantage on colorless foes during combat',],
        [/(?<=Range = 2) and (?=if foe is colorless)/, ', and '],
        [/(?<=unit's transform )conditions are met/, 'conditions are met'],
        [/if unit's transform conditions are met/, 'if conditions for transforming are met'],
        [/(?<op>≥ foe's Spd\+Res-5) during combat (?<phantom>\(excluding effects from ?【Phantom】\))/, '\k<op> \k<phantom> during combat'],
        [/If foe initiates combat, (?<near>unit is within \d spaces of an ally), (?<hp>unit's HP ≥ \d+%), and foe would reduce unit's HP to 0 during combat/,
         "If foe initiates combat and \\k<near> and \\k<hp> and unit's HP > 1 and foe would reduce unit's HP to 0",],
        [/grants:\s+"If (?<if>unit's HP > 1 and foe would reduce unit's HP to 0), unit survives with 1 HP\. \(Once per combat\. Does not stack\.\)"/,
         'and if \k<if>, unit survives with 1 HP (once per combat; does not stack).',],
        [/, and also, if foe's Spd > foe's Def at start of combat, (?<a>inflicts Spd-\d) on foe during combat; otherwise, (?<b>inflicts Def-\d) on foe during combat/,
         ", and also, if foe's Spd > foe's Def at start of combat, \\k<a> on foe during combat, and also, if foe's Spd ≤ foe's Def at start of combat, \\k<b> on foe during combat",],
        [/(?<=on unit), the following will occur based on who initiated combat: if unit initiated, (?<a>[^;.]+); if foe initiated, (?<b>[^.;]+)/,
         ', and if unit initiates combat, \k<a>, and also, if 【Bonus】 is active on unit, and if foe initiates combat, \k<b>',],
        [/(?<=if unit initiates combat) and attacks/, ' and unit attacked'],
        [/(?<all>At start of combat, if unit's HP ≥ 25%), (?<stats>grants #{STATS}\+\d) and the following status to unit during combat: "(?<win>If unit has weapon-triangle advantage, [^".]+)\. (?<lose>If [^".]+)\."/o,
         lambda { |m|
           [m[:win], m[:lose]].reduce("#{m[:all]}, #{m[:stats]} to unit during combat.") do |text, status|
             "#{text} At start of combat, #{status.sub('If', 'if').sub(',', " and unit's HP ≥ 25%,")} during combat."
           end
         },],
        [/, and,(?= grants)/, ', and'],
        [/(?<if>If unit is transformed or if foe's HP ≥ 75% at start of combat)(?<first>, and if unit's Spd ≥ foe's Spd\+1, [^.]+\. \([^)]*\)) If ≥ 6, (?<then>neutralizes effects that prevent unit's follow-up attacks)\./,
         "\\k<if>\\k<first> \\k<if>, and if unit's Spd ≥ foe's Spd+6, \\k<then> during combat.",],
        [/(?<=or )magic or staff foe initiates combat/, 'ranged magic foe initiates combat'],
        [/, if any foe's HP < unit's HP and that foe is not adjacent to another foe, (?<what>inflicts [^.]+?) ?on that foe through its next action/,
         ", \\k<what> on foes with HP ≤ unit's HP-1 who are not adjacent to another foe through their next actions",],
        [/(?<=or )if (?=another foe is within 2 spaces of that foe)/, ''],
        [/number of foes within 2 spaces of target \(excluding target\)(?= [=≥])/, 'number of foes within 2 spaces of target'],
        [/the number of foes within 2 spaces of unit \(excluding target\) ≥ the number of allies within 2 spaces of unit \(excluding unit\)/,
         'number of foes within 2 spaces of unit other than target ≥ number of allies within 2 spaces of unit',],
        [/if total bonuses on unit and penalties on foe ≥/, 'if total bonuses on unit + total penalties on foe ≥'],
        [/(?<=total bonuses on unit \+ )value of (?=total penalties)/, ''],
        [/If unit initiates combat and unit is not adjacent to any ally after combat, grants/, 'After combat, if unit initiates combat and unit is not adjacent to an ally, grants'],
        [/(?<=or )support partner's HP/, "unit's support partner's HP"],
        [/(?<=unit is within 3 spaces of )support partner(?= or)/, "unit's support partner"],
        [/(?<=grants bonus to unit's )(?<stats>#{STATS}) = (?<count>number of allies within 3 spaces of unit × 2, \+ 5) \(max 11; if support partner is within 3 spaces of unit, value is treated as 11\)/o,
         "\\k<stats> = X (if unit is within 3 spaces of unit's support partner, X = 11; otherwise, X = \\k<count>; max 11)",],
        [/if unit's #{ALL} - (?<less>\d) < the same stat of an ally within (?<n>\d) spaces, grants \+(?<plus>\d) to unit's corresponding stat during combat\./o,
         lambda { |m|
           %w[Atk Spd Def Res].map do |stat|
             "if number of allies within #{m[:n]} spaces with #{stat} > unit's #{stat}-#{m[:less]} ≥ 1, grants #{stat}+#{m[:plus]} to unit during combat."
           end.join(' At start of combat, ')
         },],
        [/Grants (?<stats>#{ALL}\+\d) to dragon allies and allies that have "effective against dragons" within (?<n>\d) spaces of unit and #{ALL}\+X to unit during combat\. \(X = number of [^×]+ × (?<times>\d)\. Maximum bonus of \+(?<max>\d) to each stat\.\)/o,
         "For allies who are dragons or effective against dragons within \\k<n> spaces, grants \\k<stats> to ally during combat. Grants #{ALL}+X to unit during combat " \
         '(X = number of allies who are dragons or effective against dragons within \k<n> spaces × \k<times>; max \k<max>).',],
        [/(?<=, )and inflicts -6 on the highest and second highest stat values between Atk, Spd, Def, and Res for each ally within 2 spaces of unit/,
         'and inflicts -6 on the two highest stats of each ally within 2 spaces of unit',],
        [/inflicts (?<what>#{STATS}-\d, ?【Panic】, and ?【\w+】) ?on foes on the enemy team with the highest Atk, Spd, and Def and foes within 2 spaces of those foes/o,
         %w[Atk Spd Def].map { |stat| "inflicts \\k<what> on foes with the highest #{stat} and foes within 2 spaces of those foes" }.join(' and '),],
        [/the number of flying allies or allies with Triangle Attack active within 3 columns or 3 rows centered on unit \(excluding unit\) is ≥ 2/,
         'number of flying or 【Triangle Attack】 allies within 3 rows or 3 columns centered on unit ≥ 2',],
        [/At start of turn, if unit is within 2 spaces of an armored ally, an infantry ally with Range = 1, or a flying ally with Range = 1, (?<what>grants .+?) to unit and those allies for 1 turn/m,
         lambda { |m|
           near = 'if unit is within 2 spaces of an armored ally or unit is within 2 spaces of an infantry ally with Range = 1 or unit is within 2 spaces of a flying ally with Range = 1'
           ['unit and armored allies within 2 spaces of unit', 'infantry allies with Range = 1 within 2 spaces of unit',
            'flying allies with Range = 1 within 2 spaces of unit',].map { |who| "At start of turn, #{near}, #{m[:what]} to #{who} for 1 turn" }.join('. ')
         },],
        # inside `For foes ...`
        [/(?<=For foes within #{THREE}, inflicts )(?<stats>#{STATS}-\d), neutralizes bonuses to (?<b>#{STATS}), neutralizes effects that grant "Special cooldown charge \+X", and those foes cannot make/o,
         "\\k<stats>, neutralizes foe's bonuses to \\k<b>, neutralizes effects that grant \"Special cooldown charge +X\" to foe, and foe cannot make",],
      ].freeze

      # what a weapon adds once refined for an effect
      ADDED = [
        [/(?<=number of allies within 3 spaces × 5)\. \(Excluding area-of-effect Specials; (?<limit>max \d+)\.\)/,
         ' (\k<limit>; excluding area-of-effect Specials).',],
        [/including as part of Specials that trigger before combat/, 'including when dealing damage with a Special triggered before combat'],
        [/if foe does not have a Special skill, penalty = (?<n>\d+)/, 'if foe does not have a Special skill, value is treated as \k<n>'],
        # the duration is only told after the definition of the status
        [/(?<=grants )(?<stats>#{STATS}\+\d) and ?(?<status>【Cancel Affinity】) ?to unit and allies within 2 spaces of unit(?=\.?\z)/o,
         '\k<stats> and \k<status> to unit and allies within 2 spaces of unit for 1 turn',],
        [/inflicts status on those foes preventing counterattacks/, 'inflicts status preventing counterattacks on those foes'],
        [/If unit is within (?<n>\d) spaces of support partner, (?<grants>grants #{STATS}\+\d) to that ally during combat/o,
         'For support partner within \k<n> spaces of unit, \k<grants> to ally during combat',],
        # `unit` is the one with the weapon, not the one of the combat
        [/(?<=For allies within 3 spaces of unit, )(?<bonus>grants bonus to ally's #{STATS}[^.]*? = )current bonus on each of unit's stats (?<note>\([^)]*\))(?<damage>[^.]*? total bonuses on )unit\b/o,
         '\k<bonus>current bonus on each stat of the skill owner \k<note>\k<damage>the skill owner',],
        [/Inflicts (?<stats>#{STATS}-X) on (?<foes>foes within 3 spaces of unit) during combat \(X = the greater of unit's current bonus or foe's current penalty on each stat\)/o,
         "For \\k<foes>, inflicts \\k<stats> on foe during combat (X = the greater of the skill owner's current bonus or foe's current penalty on each stat)",],
      ].freeze

      SELF_AREA = / within \d spaces(?: of (?:unit|target))?/
      TERMS = [
        [/\A(?<stat>(?:unit|foe)'s #{STAT}) during combat\z/o, ->(m) { Formula.parse(m[:stat]) }],
        [/\A(?<each>current (?:bonus|penalty) on each of (?:unit|foe)'s stats) during combat\z/, ->(m) { Formula.parse(m[:each]) }],
        [/\A(?:the )?value of (?<highest>highest total .+)\z/, ->(m) { Formula.parse(m[:highest]) }],
        # `Calculates each stat bonus independently`
        [/\Ahighest bonus on (?<area>allies#{SELF_AREA})\z/o, ->(m) { Formula.among({ 'each' => 'bonus' }, m[:area]) }],
        [/\A(?:the )?greater of the skill owner's current bonus or foe's current penalty on each stat\z/,
         ->(_) { { 'greatest' => [{ 'each' => 'bonus', 'of' => 'owner' }, { 'each' => 'penalty', 'of' => 'foe' }] } },],
        [/\Atotal bonuses on the skill owner\z/, ->(_) { { 'total' => 'bonus', 'of' => ['owner'] } }],
        [/\Atotal (?<kind>bonuses|penalties) on (?<who>unit|foe)'s (?<a>#{STAT}) and (?<b>#{STAT})\z/o,
         ->(m) { { 'total' => Formula::KINDS.fetch(m[:kind]), 'of' => [m[:who]], 'stats' => Vocabulary.stats("#{m[:a]}/#{m[:b]}") } },],
        [/\Atotal (?<kind>bonuses|penalties) on the (?<area>foe within \d spaces of target) \(including target\) who has the highest total \k<kind>\z/,
         ->(m) { Formula.parse("highest total #{m[:kind]} among #{m[:area].sub('foe', 'target and foes')}") },],
        [/\Adamage dealt to unit as of start of combat\z/, ->(_) { { 'damage_taken' => 'unit', 'at' => 'start_of_combat' } }],
        # all of them but those which are at most the ones of the foe
        [%r{\Anumber of unit's max HP/Atk/Spd/Def/Res stats that are greater than foe's stats at start of combat\z},
         lambda { |_|
           stats = %w[hp atk spd def res]
           { 'sum' => [stats.size, { 'product' => [{ 'stats_reached' => stats, 'plus' => 0 }, -1] }] }
         },],
        [/\Amax Special cooldown count value\z/, ->(_) { { 'max_cooldown' => 'unit' } }],
      ].freeze

      AURA = /Inflicts (?<items>#{STATS}-\d) on (?<foes>foes within [^.,]*?(?:of|on) unit)(?: during combat)?(?:,| and) (?<rest>neutralizes those foe[^(.]*?(?: \(from [^)]*\))?) during combat(?=\.| \(only)/o
      SPECIFIED = /At start of turns 1 through 5, inflicts ?(?<slow>【Gravity】) ?on foe on the enemy team with the lowest specified stat \(see below\), and also, inflicts (?<what>#{STATS}-\d ?and ?【\w+】) ?on that foe and foes within (?<n>\d) spaces of that foe through their next actions(?=\.)/o

      # `based on <count>: if ≥ 1, ...; if ≥ 2, ...; and if ≥ 3, ...`
      TIER = /(?:[;,"]|\.(?: \([^)]*\))?)"? (?:and )?(?=if (?:≥|=) \d)/i
      TIERS = [
        /(?<if>If unit initiates combat or is within 2 spaces of an ally), (?<first>grants #{STATS}\+\d+ to unit during combat) and grants effects to unit based on (?<count>the total value of bonuses on the 3 allies with the highest bonus totals) \(excluding unit\): (?<tiers>if ≥ 10, .+?attack\.)/o,
        /(?<if>At start of combat, if unit's HP ≥ 25%), (?<first>inflicts [^.]+?), and also, following effects will occur based on the value of (?<count>total bonuses on unit \+ value of total penalties on foe): (?<tiers>if ≥ 5, .+?\.)"/,
        /(?<if>If unit initiates combat or the number of allies adjacent to unit ≤ 1), (?<first>grants [^.]+?), and inflicts the following effects based on the (?<count>number of foes within 2 spaces of target \(excluding target\)) during combat: (?<tiers>if = 1, [^.]+)\./,
      ].freeze
      HORN = /The following effects will occur during unit's combat based on the number of allies within #{THREE}: (?<tiers>if ≥ 1, .+?follow-up attack)\. \(If unit is within 2 spaces of a structure[^)]*\)/o
      TEAM_TIERS = /At start of turn, grants the following effects to (?<who>unit and allies within 2 spaces of unit) based on the (?<count>number of allies within 2 spaces of unit):\s+if ≥ 1, grants ?(?<a>【[^】]+】) ?for 1 turn; if ≥ 2, grants ?(?<b>【[^】]+】)\./

      CONDITIONS = [
        [/\Ait is not unit's first combat initiated by either side that turn\z/, ->(_) { { 'type' => 'first_combat_of_turn', 'negated' => true } }],
        [/\Afoe is not a beast or dragon foe\z/, ->(_) { { 'type' => 'weapon', 'who' => 'foe', 'weapons' => %w[beast dragon], 'negated' => true } }],
        [/\Afoe is non-magic\z/, ->(_) { { 'type' => 'weapon', 'who' => 'foe', 'weapons' => ['magic'], 'negated' => true } }],
        [/\Aranged magic foe initiates combat\z/,
         ->(_) { { 'all' => [{ 'type' => 'initiates', 'who' => 'foe' }, { 'type' => 'weapon', 'who' => 'foe', 'weapons' => %w[magic staff] }] } },],
        [/\Afoe is (?<color>red|blue|green|colorless)\z/, ->(m) { { 'type' => 'color', 'who' => 'foe', 'color' => m[:color] } }],
        [/\Aunit is equipped with a Special and unit's Special cooldown count ≤ (?<n>\d)(?: at start of combat)?\z/,
         lambda { |m|
           { 'all' => [{ 'type' => 'has_special', 'who' => 'unit' },
                       { 'type' => 'count_compare', 'expr' => "unit's Special cooldown count at start of combat", 'op' => '≤', 'value' => m[:n].to_i,
                         'formula' => { 'cooldown' => 'unit', 'at' => 'start_of_combat' }, },] }
         },],
        [/\Aanother foe is within (?<n>\d) spaces of that foe\z/,
         ->(m) { { 'type' => 'target_exists', 'target' => { 'who' => 'foes', 'within' => m[:n].to_i, 'of' => 'foe' } } },],
        [/\A(?<who>unit|foe)'s (?<stat>#{STAT}) (?<op>≥|≤|>|<) (?<other>unit|foe)'s (?<stat2>#{STAT})(?:(?<sign>[+-])(?<plus>\d+))? at start of combat\z/o,
         ->(m) { Conditions.stat_compare(m).merge('at' => 'start_of_combat') },],
        [/\Aan ally is within 7 rows and 7 columns centered on unit\z/, ->(_) { { 'type' => 'near_ally', 'who' => 'unit', 'square' => 7 } }],
        [/\Aan ally is within (?<rows>\d) rows and (?<columns>\d) columns centered on unit\z/,
         ->(m) { { 'type' => 'target_exists', 'target' => rectangle(m) } },],
        [/\A(?<penalty>penalty) is active on foe's (?<stats>#{STAT}(?:, #{STAT})*,? or #{STAT})\z/o,
         ->(m) { { 'type' => 'has_penalties', 'who' => 'foe', 'stats' => m[:stats].scan(/#{STAT}/o).map(&:downcase) } },],
        [/\Athere is an? (?<kinds>#{OnMap::KINDS}(?:, #{OnMap::KINDS})*,? or #{OnMap::KINDS}) ally on (?:the map|your team)\z/o,
         ->(m) { { 'type' => 'target_exists', 'target' => { 'who' => 'allies', 'map' => true, 'classes' => m[:kinds].scan(/#{OnMap::KINDS}/o) } } },],
        [/\Aunit is within (?<n>\d) spaces of an? (?<move>infantry|flying|armored|cavalry)? ?ally with Range = (?<range>\d)\z/,
         ->(m) { { 'type' => 'near_ally', 'who' => 'unit', 'within' => m[:n].to_i, 'move' => m[:move], 'range' => m[:range].to_i }.compact },],
        [/\Aunit is within (?<n>\d) spaces of a beast ally that can equip Sing or Dance\z/,
         ->(m) { { 'type' => 'target_exists', 'target' => { 'who' => 'allies', 'within' => m[:n].to_i, 'weapons' => ['beast'], 'refresher' => true } } },],
        [/\Aunit or an ally on the map has HP ≤ (?<n>\d+)%(?: at start of combat)?\z/,
         lambda { |m|
           { 'type' => 'target_exists', 'target' => { 'who' => 'allies', 'include' => 'unit', 'map' => true, 'hp' => { 'op' => '≤', 'value' => m[:n].to_i } } }
         },],
        [/\Afoe has a Special skill and that foe's maximum Special cooldown count is reduced(?: \(Special trigger is accelerated\))?\z/,
         ->(_) { { 'type' => 'special_accelerated', 'who' => 'foe' } },],
        [/\Afoe's (?<a>#{STAT}) or (?<b>#{STAT}) ≥ (?<n>\d+)(?<start> at start of combat)?\z/o,
         lambda { |m|
           rest = { 'op' => '≥', 'value' => m[:n].to_i, 'at' => m[:start] && 'start_of_combat' }.compact
           { 'any' => [m[:a], m[:b]].map { |stat| { 'type' => 'stat_threshold', 'who' => 'foe', 'stat' => stat.downcase, **rest } } }
         },],
        [/\Anumber of flying or 【(?<status>[^】]+)】 allies within (?<n>\d) rows or \d columns centered on unit ≥ (?<value>\d)\z/,
         ->(m) { flying_or_with(m) },],
        [/\Anumber of allies within (?<n>\d) spaces with (?<stat>#{STAT}) > unit's #{STAT}-(?<less>\d) ≥ 1\z/o,
         lambda { |m|
           filter = { 'stat' => m[:stat].downcase, 'op' => '>', 'plus' => -m[:less].to_i }
           { 'type' => 'target_exists', 'target' => { 'who' => 'allies', 'within' => m[:n].to_i, 'filter' => filter } }
         },],
        [/\A(?<a>number of foes within \d spaces of unit other than target) (?<op>≥) (?<b>number of allies within \d spaces of unit)\z/, ->(m) { more_foes(m) }],
      ].freeze

      TARGETS = [
        [/\Aallies within (?<rows>\d) rows and (?<columns>\d) columns centered on unit\z/, ->(m) { rectangle(m) }],
        [/\Afoes \(excluding dragons\) within (?<n>\d) spaces\z/, ->(m) { { 'who' => 'foes', 'within' => m[:n].to_i, 'other_than' => ['dragon'] } }],
        [/\Aadjacent magic and staff allies\z/, ->(_) { { 'who' => 'allies', 'within' => 1, 'weapons' => %w[magic staff] } }],
        [/\A(?<kinds>[a-z]+(?:, [a-z]+)+,? and [a-z]+) foes with HP < unit's HP in cardinal directions\z/,
         lambda { |m|
           { 'who' => 'foes', 'cardinal' => true, 'filter' => { 'stat' => 'hp', 'op' => '<' }, 'weapons' => Conditions.list(m[:kinds]).map { |name| name.sub('dragonstone', 'dragon') } }
         },],
        [/\A(?:(?<include>unit) and )?(?:(?<move>infantry|flying|armored|cavalry) )?allies with Range = (?<range>\d) within (?<n>\d) spaces of unit\z/,
         lambda { |m|
           { 'who' => 'allies', 'include' => m[:include], 'within' => m[:n].to_i, 'move' => m[:move], 'range' => m[:range].to_i }.compact
         },],
        [/\Afoes within (?<n>\d) columns centered on target\z/, ->(m) { { 'who' => 'foes', 'columns' => m[:n].to_i, 'of' => 'target' } }],
        [/\Aunit and the ally with the highest (?<stats>#{STAT}(?:\+#{STAT})*)(?: total)?\z/o,
         ->(m) { { 'who' => 'ally', 'include' => 'unit', 'highest' => m[:stats].downcase.split('+') } },],
        [/\Aunit and support partner, magic, or staff allies within (?<n>\d) spaces of unit with Special cooldown count at its maximum value(?: - (?<minus>\d))?\z/,
         lambda { |m|
           { 'who' => 'allies', 'include' => 'unit', 'within' => m[:n].to_i, 'weapons' => %w[magic staff], 'or_partner' => true, 'cooldown_from_max' => m[:minus].to_i }
         },],
      ].freeze

      EFFECTS = [
        [/\Aneutralizes ally's penalties\z/i, ->(_) { { 'type' => 'neutralize', 'what' => 'penalties', 'who' => 'ally' } }],
        [/\AUnit is immune to 【Penalty】\z/i, ->(_) { { 'type' => 'immune', 'statuses' => ['Penalty'], 'target' => { 'who' => 'unit' } } }],
        [/\AUnit can move to a space within (?<n>\d) spaces of any ally with ?【(?<status>[^】]+)】\z/i,
         ->(m) { { 'type' => 'warp', 'within' => m[:n].to_i, 'status' => m[:status] } },],
        [/\AUnit can move to a space adjacent to a beast ally that can equip Sing or Dance\z/i,
         ->(_) { { 'type' => 'warp', 'within' => 1, 'target' => { 'who' => 'allies', 'map' => true, 'weapons' => ['beast'], 'refresher' => true } } },],
      ].freeze

      module_function

      # `5 rows and 3 columns`: both limits together, unlike `rows` with `columns`
      def rectangle(match)
        rows, columns = match.values_at(:rows, :columns).map(&:to_i)
        { 'who' => 'allies', **(rows == columns ? { 'square' => rows } : { 'rectangle' => { 'rows' => rows, 'columns' => columns } }) }
      end

      # an ally which is both counts once
      def flying_or_with(match)
        area = { 'who' => 'allies', 'rows' => match[:n].to_i, 'columns' => match[:n].to_i }
        flying = { 'move' => 'flying' }
        status = { 'status' => match[:status] }
        counts = [flying, status].map { |only| { 'count' => area.merge(only) } }
        { 'type' => 'count_compare', 'expr' => "number of flying allies or allies with #{match[:status]}", 'op' => '≥', 'value' => match[:value].to_i,
          'formula' => { 'sum' => [*counts, { 'product' => [{ 'count' => area.merge(flying, status) }, -1] }] }, }
      end

      def more_foes(match)
        first, second = [match[:a], match[:b]].map { |expr| { 'count' => Targets.parse(expr.delete_prefix('number of ')) } }
        { 'type' => 'count_compare', 'expr' => "#{match[:a]} - #{match[:b]}", 'op' => match[:op], 'value' => 0,
          'formula' => { 'sum' => [first, { 'product' => [second, -1] }] }, }
      end

      def normalize(text)
        text = text.gsub(AURA) { aura(::Regexp.last_match) }
        text = text.gsub(SPECIFIED) { specified(::Regexp.last_match) }
        text = text.gsub(HORN) { horn(::Regexp.last_match) }
        text = text.gsub(TEAM_TIERS) { team(::Regexp.last_match) }
        text = TIERS.reduce(text) { |result, pattern| result.gsub(pattern) { tiers(::Regexp.last_match) } }
        [*WORDINGS, *ADDED].reduce(text) do |result, (from, to)|
          to.is_a?(Proc) ? result.gsub(from) { to.call(::Regexp.last_match) } : result.gsub(from, to)
        end
      end

      def aura(match)
        rest = THOSE_FOES.reduce(match[:rest]) { |result, (from, to)| result.gsub(from, to) }
        "For #{match[:foes]}, inflicts #{match[:items]} on foe, #{rest} during combat"
      end

      # one stat for each turn
      def specified(match)
        %w[HP Atk Spd Def Res].each.with_index(1).map do |stat, turn|
          "At start of turn, if it is turn #{turn}, inflicts #{match[:slow]} on all foes with the lowest #{stat} and inflicts #{match[:what]} on " \
            "foes with the lowest #{stat} and foes within #{match[:n]} spaces of those foes through their next actions"
        end.join('. ')
      end

      def team(match)
        { 1 => match[:a], 2 => match[:b] }.map do |n, status|
          "At start of turn, if #{match[:count]} ≥ #{n}, grants #{status} to #{match[:who]} for 1 turn."
        end.join(' ')
      end

      NEAR = 'unit is within 2 spaces of a structure that a foe can destroy'

      # near a structure, there are at least 3 allies: the highest tier
      def horn(match)
        area = "number of allies within #{THREE}"
        steps = match[:tiers].split(TIER).map do |step|
          step = step.sub(/X = number of allies in the area × 3; max 9/, "if #{NEAR}, X = 9; otherwise, X = #{area} × 3; max 9")
          from, effects = /\Aif (≥ \d), (.+)\z/m.match(step).captures
          "If #{area} #{from} or if #{NEAR}, #{effects} during combat."
        end
        steps.join(' ')
      end

      def tiers(match)
        whole = match.names.include?('if') ? match[:if] : nil
        steps = match[:tiers].delete_suffix('.').split(TIER).map { |step| tier(step, match[:count], whole) }
        first = "#{whole}, #{match[:first].sub(/(?<!during combat)\z/, ' during combat')}." if whole
        text = [first, *steps].compact.join(' ').to_s.delete_suffix('.')
        match[0].end_with?('.', '."') ? "#{text}." : text
      end

      def tier(step, count, whole)
        from, effects = /\Aif (?<from>(?:≥|=) \d+(?: and foe initiates combat)?), (?<effects>.+)\z/im.match(step).captures
        only = whole ? "#{whole}, and if" : 'If'
        "#{only} #{"#{count} #{from}".sub(' and foe', ', and if foe')}, #{effects.sub(/\A"([^"]+)\z/, '\1').sub(/\A"(.+)"\z/, '\1').delete_suffix('.')}#{' during combat' unless effects.include?('during combat')}."
      end
    end
  end
end
