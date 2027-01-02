# frozen_string_literal: true

module FehDataBuilder
  module Description
    # The wordings of books 1 and 2, written like those of the later books. They are read first.
    module Synonyms
      STATS = Vocabulary::STATS
      RANGED = 'bow, dagger, magic, or staff'
      NOT_MAGIC = %w[sword lance axe bow dagger staff dragon beast].freeze
      # `converts bonuses on foe into penalties through its next action`: 強化を＋ではなく－とする, the status Panic;
      # without a duration, the bonuses there are really converted
      UNTIL = 'through (?:its|their) next actions?'

      WEAPONS = '(?:(?:or )?(?:sword|lance|axe|bow|dagger|magic|staff|dragonstone|beast),? ?)+(?= damage)'
      BONUSES_OF = { 'magic' => 'foe uses magic', 'cavalry and flying' => 'foe is cavalry or flying' }.freeze

      TABLE = [
        # one spelling and one wording for the note which leaves these Specials out
        [/area[- ]+of[- ]+effect/, 'area-of-effect'],
        [/\bexcludes (?=area-of-effect Specials)/, 'excluding '],
        [/\bexcept when dealing damage with (?=area-of-effect Specials)/, 'excluding '],
        [/\bExcept when dealing damage with (?=area-of-effect Specials)/, 'Excluding '],
        [/\bexcluding when dealing damage with an area-of-effect Special\b(?!s)/, 'excluding area-of-effect Specials'],
        [/\b(?<uses>(?:once|twice) per combat), (?=excluding area-of-effect Specials)/, '\k<uses>; '],
        [/(?<=Grants )(?<stats>#{STATS}) (?=\+\d+ to)/o, '\k<stats>'],
        [/If unit initiates combat, (?=converts bonuses on)/, 'After combat, if unit initiates combat, '],
        [/converts bonuses on (?!unit )(?<who>[^.,"]+?) into penalties (?<until>#{UNTIL})/o, 'inflicts 【Panic】 on \k<who> \k<until>'],
        [/(?<what>inflicts #{STATS}-\d+) on that foe and bonuses on that foe become penalties/o, '\k<what> and 【Panic】 on that foe'],
        [/(?<=on foe)(?= on the enemy team with the lowest #{STATS} through)/o, 's'],
        [/(?<lowest>on the enemy team with the lowest \w+ and any foe)(?= within)/, '\k<lowest>s'],
        [/(?<=on )foes within (?<n>\d) spaces of (?<those>foes on the enemy team with the lowest \w+)/, '\k<those> and any foes within \k<n> spaces of those foes'],
        [/(?<if>If unit's HP = 100% at start of combat and unit initiates combat), unit attacks twice, but (?<hurt>deals \d+ damage to unit) after combat\./,
         "\\k<if>, unit attacks twice. After combat, if unit's HP = 100% at start of combat, and if unit initiates combat, \\k<hurt>.",],
        [/After Special triggers, unit's next attack deals damage = (?<value>\d+% of unit's Res)\. \(Resets at the end of combat\.\)/,
         "Unit's next attack after its Special deals damage = \\k<value>. (Resets at end of combat.)",],
        [/(?<hurt>deals \d+ damage to (?<who>non-magic foes within \d columns centered on unit)),? and inflicts status on those foes preventing counterattacks/,
         '\k<hurt> and inflicts status preventing counterattacks on \k<who>',],
        [/(?<=to )unit and allies for one turn, and also, if any unit or ally's Special cooldown count is at its maximum value, grants them (?<count>Special cooldown count-\d)/,
         'unit and allies on the map for 1 turn, and also, grants \k<count> to unit and allies on the map with Special cooldown count at its maximum',],
        [/All effects granted only if the number of that unit or ally's movement type on the current team is ≤ 2/, "Granted only if number of that ally's movement type on current team ≤ 2"],
        [/Granted only if number of those allies' movement types on current team ≤ 2/, "Granted only if number of that ally's movement type on current team ≤ 2"],
        [/if foe initiates combat or if a bonus granted by a skill like Rally or Hone is not active on foe/i, 'if foe initiates combat, or if foe has no stat bonuses'],
        [/Adds (?<value>\d+% of total bonuses on foe) to (?<stats>unit's #{STATS}) during combat/o, 'Grants bonus to \k<stats> during combat = \k<value>'],
        [/if foe's HP ≤ unit's HP-(?<n>\d) and foe is in cardinal direction and uses #{RANGED}, foe cannot move more than 1 space through its action/o,
         "inflicts \"restricts movement to 1 space\" on ranged foes in cardinal directions with HP ≤ unit's HP-\\k<n> through their next actions",],
        [/In combat against a dragon foe,/, 'If foe uses dragonstone,'],
        [/or if unit is in combat against a dragon foe/, 'or if foe uses dragonstone'],
        [/foe cannot counterattack or make a follow-up attack/, 'foe cannot counterattack, and foe cannot make a follow-up attack'],
        [/If (?<moves>armored or cavalry) foe uses (?=#{RANGED})/o, 'If foe is \k<moves>, and if foe uses '],
        [/grants Special cooldown count-1 to unit for each (?<weapon>\w+) ally on your team \(including unit\)/, 'grants Special cooldown count-X to unit (X = number of \k<weapon> units on team)'],
        [%r{If unit survives, get 1\.5x (?<what>[a-z/]+) from a Training Tower map}, 'While unit survives, gets 1.5x \k<what> from a Training Tower map'],
        # --- book 1
        [/(?<=, )unit recovers (?<hp>\d+) HP(?=\.)/, 'restores \k<hp> HP to unit'],
        [/if (?<allies>adjacent allies|allies within \d spaces) use (?<weapons>#{WEAPONS}) damage, (?<grants>grants #{STATS}\+\d+) to those allies(?<during> during combat)?/io,
         lambda { |m|
           allies = m[:allies].sub('adjacent allies', 'allies within 1 spaces')
           "#{m[:grants]} to #{m[:weapons].sub('dragonstone', 'dragon')} #{allies}#{m[:during]}"
         },],
        [/if an ally is within (?<n>\d) spaces of unit, (?=grants)/i, 'if unit is within \k<n> spaces of an ally, '],
        [/(?<=on target and foes within )(?<n>\d) spaces (?=through)/, '\k<n> spaces of target '],
        [/Neutralizes (?<who>cavalry and flying|magic) foe(?:s'|'s|s’) bonuses/, ->(m) { "If #{BONUSES_OF.fetch(m[:who])}, neutralizes foe's bonuses" }],
        [/If foe initiates combat or, at start of combat, if (?=foe's HP)/, 'At start of combat, if foe initiates combat or if '],
        [/If unit initiates combat, inflicts status on foe restricting movement to 1 space/, 'After combat, if unit initiates combat, inflicts "restricts movement to 1 space" on foe'],
        [/Reduces damage from magic foe's first attack/, "If foe uses magic, reduces damage from foe's first attack"],
      ].freeze

      EFFECT_GRAMMAR = [
        [/\ANeutralizes all weapon-triangle advantage granted by unit's and foe's skills\z/i, ->(_) { { 'type' => 'neutralize', 'what' => 'triangle_adept' } }],
        [/\A(?<how>neutralizes|reverses) weapon-triangle advantage granted by (?<who>unit|foe)'s skills\z/i,
         ->(m) { { 'type' => 'cancel_affinity', 'who' => m[:who], **(m[:how].casecmp?('reverses') ? { 'reverse' => true } : {}) } },],
        [/\ASkills with "effective against (?<kind>dragon)s" are effective against unit\z/i,
         ->(m) { { 'type' => 'weakness', 'who' => 'unit', 'against' => [m[:kind]] } },],
      ].freeze

      CONDITION_GRAMMAR = [
        [/\Afoe has no stat bonuses\z/, ->(_) { { 'type' => 'rally_bonus_active', 'who' => 'foe', 'negated' => true } }],
      ].freeze

      TARGET_GRAMMAR = [
        [/\Afoes on the enemy team with the lowest (?<stat>Atk|Spd|Def|Res)\z/, ->(m) { { 'who' => 'foes', 'map' => true, 'lowest' => Vocabulary.stats(m[:stat]) } }],
        [/\Aunit and allies on the map with Special cooldown count at its maximum\z/,
         ->(_) { { 'who' => 'allies', 'include' => 'unit', 'map' => true, 'cooldown_from_max' => 0 } },],
        [/\Anon-magic foes within (?<n>\d) columns centered on unit\z/,
         ->(m) { { 'who' => 'foes', 'columns' => m[:n].to_i, 'weapons' => NOT_MAGIC } },],
        [/\Aranged (?<foes>foes in cardinal directions with .+)\z/,
         ->(m) { Targets.parse(m[:foes]).merge('weapons' => %w[bow dagger magic staff]) },],
        [/\A(?<weapon>magic) units on team\z/, ->(m) { { 'who' => 'allies', 'map' => true, 'include' => 'unit', 'weapons' => [m[:weapon]] } }],
      ].freeze

      module_function

      def normalize(text) = Phrasings.rewrite(text, TABLE)
    end
  end
end
