# frozen_string_literal: true

module FehDataBuilder
  module Description
    # The notes which add nothing to the data: `{ 'type' => 'reminder', 'text' => <as written> }`. Each of their parts is
    # an explanation, a rule which the game applies to every effect of this kind, or something which is already set on the
    # node (`uses`, `variables`, `max`...): this one is compared with the node. A note with any other part stays a
    # `text`: the engine does not execute its effect.
    module Reminders
      EXPLANATIONS = /\A(?:#{[
        /also activates if conditions are met due to effects after combat/,
        /Skill cannot be inherited/,
        /Ignores reductions to (?:Def|Res) from Special skills(?: like Lunar Flash(?: II)?)?/,
        /minimum penalty of 1/,
        /if unit does not have a Special skill, penalty = 1/,
        /if multiple allies meet the above conditions, only highest value applied/,
        /stacks with other damage reduction effects, like that from ?【Deep Star】/,
        /excludes warp spaces in Rival Domains/,
        /If a Divine Vein effect is applied, destroyed, and neutralized at the same time, application, destruction, and neutralization of the effect are processed in order/,
        /does not trigger when affected by effects of traps in Aether Raids during Canto/,
        /this effect has priority over other similar effects(?: aside from Share Spoils|, including Time Is Light)?/,
        /in such cases, these other similar effects are treated as not having triggered/,
        /if this status and Share Spoils are both active at the same time, they are both treated as having been triggered/,
        /other similar effects aside from Share Spoils are treated as not having triggered/,
        /when this effect triggers, other similar effects granted to allies are considered triggered and vice-versa/,
        /does not prevent effects that designate a specific status to be canceled/,
        /this calculation stacks with other effects that calculate damage at X% such as Potent Follow/,
        /includes effects such as the "once per combat" from Armored Floe and "twice per combat" from Armored Ice Cap/,
        /does not include damage reductions for the "first attack," etc/,
        /rounded down/,
        /Special trigger is accelerated/,
        /triggers only when X ≥ 1/,
        /excluding when deployed as a cohort using Pair Up/,
        /including when (?:unit|unit or ally|they) attacks? twice or performs? a follow-up attack/,
        /does not affect skill effects that trigger based on attribute(?:, such as "[^"]+")?/,
        /Effect only active if team includes three or fewer Mythic Heroes, including unit/,
        /Stacks with effects of skills like Sol/,
        /"max HP before entering battle" means unit's max HP excluding HP increases from Legendary Effects, Mythic Effects, Bonus Heroes, etc/,
        /effects that reduce damage during combat do not apply/,
        /excluding certain foes, such as Røkkr/,
        /effects do not stack even if ally conditions overlap/,
        /for staff Assist skills, stat value is determined after Assist skill is used/,
        /resets at end of combat/,
        /excluding guaranteed or prevented follow-ups/,
        /calculates each (?:stat|value) independently/,
        /does not stack with (?:other )?non-Special effects that allow unit to survive with 1 HP if foe's attack would reduce (?:unit's )?HP to 0/,
        /Special cooldown charge granted even if foe's attack deals 0 damage/,
        /This changes unit's and foe's weapon-triangle-advantage state by one stage:\s+disadvantage <-> no advantage <-> advantage/,
        /unless space is impassable terrain/,
        /cannot exceed the foe's maximum Special cooldown/,
        /when an effect such as ?【Feud】 ?is triggered for allies, excluding unit, that effect will also neutralize this skill's "[^"]+" effect on their foes/,
        # Assists
        /if another effect that grants action to (?:unit|ally) has been activated at the same time, this effect is also considered to have been triggered/,
        /Neither can go above their max HP/,
        /if any/,
        # Duo Skills
        /Allies with Sing or Dance can be granted this effect as well/,
        /If multiple (?:units|allies) meet the (?:above )?conditions, effect will not trigger/,
        /Unit can move 1 extra space even if adjacent ally is not a flying ally/,
        /neutralizes the first applicable ?【Bonus】 ?effects on foe's list of active effects/,
        /Does not neutralize stat bonuses of foes inflicted with Panic/,
        /excludes boosted Special effects from engaging/,
        /for foes who have not yet taken an action in Summoner Duels, instead of inflicting this effect, ends their action immediately/,
        # support partners
        /if support partner(?: other than cavalry with a Range = 2)? is on player team, (?:targets|target ally is) any support partner(?: within \d+ spaces of unit)?/,
        /otherwise, (?:targets|target ally is) (?:any ally|(?:the )?ally with (?:the )?highest (?:max )?(?:HP|Atk|Spd|Def|Res)(?: on player team)?(?: at start of battle)?(?: within \d+ spaces of unit)?(?:, excluding unit(?: and cavalry allies with Range = 2)?)?)/,
        /"at start of battle" excludes increases to (?:HP|Atk|Spd|Def|Res) granted after (?:ally|unit|foe) is deployed(?:, such as Legendary Effects, Mythic Effects, Bonus Heroes, Great Talent, etc)?/,
        /if number of allies that qualify ≥ 2, it's treated as though there is no target ally/,
        /if more than one support partner is present, effect is not granted/,
        /if unit is within \d+ spaces of more than one support partner, swap does not occur/,
        /does not stack with other similar effects/,
        /when this effect triggers, other similar effects granted to unit are considered triggered and vice-versa/,
        /including unit and (?:target|that ally)/,
        /Excludes unit/,
        /Using this skill has no effect on Special cooldown charge(?: and unit does not gain EXP or SP)?/,
        # movement
        /(?:in either case, )?[dD]oes not affect foes with Pass skills(?: or warp effects from structures, like camps and fortresses in Rival Domains)?/,
        /that turn only/,
        # Styles
        /unit cannot attack (?:adjacent foes|foes 2 spaces away)/,
        /Røkkr take at least 1 damage/,
        # Savior
        /triggers only if unit is not equipped with a skill that can trigger (?:the|another) Savior effect/,
        /if unit is granted multiple statuses that enable ?["【]Savior["】] ?effects to trigger, ?【?Savior】? ?will not trigger/,
        /Only the Undefended status is neutralized, does not neutralize effects such as "[^"]+"/,
        /only highest value applied/,
        /does not stack/,
        /moving over (?:this|these) spaces? costs \+1 movement/,
        /does not apply to "cannot be slowed by terrain" effects/,
        /movement cost cannot exceed unit's allowed movement/,
        # Canto
        /this effect is not treated as an Assist skill(?:, nor is it treated as a Sing or Dance skill)?/,
        /if similar effects are active, this effect does not trigger/,
        /if a skill belonging to that ally triggers an effect that grants them another action, such as Galeforce, this effect is treated as not having triggered/,
        /if a skill not belonging to that ally triggers an effect that grants that ally another action at the same time as this effect, this effect is also considered to have been triggered/,
        /granted bonuses exclude stat bonuses inverted by Panic/,
        # experience and points
        /using this skill has no effect on Special cooldown charge and unit does not gain EXP or SP/,
        /If the Turn Limit is \d+, it will increase to \d+, etc/,
        /Does not affect structures that cannot be destroyed/,
        /Destroyed defensive structures are not counted/,
        /Cannot exceed the unit's maximum Special cooldown/,
        /If False Start is inflicted at the same time that start-of-turn effects trigger for the opponent, effects other than healing, damage, or Divine Vein will trigger simultaneously/,
        /"first attack" normally means only the first strike/,
        /Combos with Phantom (?:Spd|Res)/,
        /Calculates reduction before combat/,
        /Bonus granted to unit even if no allies are within \d spaces/,
        /If that ally does not have a Special skill, this skill has no effect/,
        /Neutralizes Special cooldown count reductions after combat, but skills that Accelerate and Slow Specials? are still effective/,
        /If unit and foe both have this weapon equipped, effect is calculated first for whoever initiates combat/,
        /Ignores reductions to Res from Special skills/,
        /If area-of-effect Special triggers outside of combat, checks stats and conditions for damage reduction at time of trigger and again at start of combat/,
        # Petrify
        /Specified stats: Turn 1 = HP, Turn 2 = Atk, Turn 3 = Spd, Turn 4 = Def, Turn 5 = Res/,
        /from skills like Fortify, Rally, etc/,
        /otherwise, unit reverts/,
        /excluding unit/,
        /bonuses converted into penalties/,
        /Even though the effect is neutralized, the Panic status remains, and is treated as a Penalty status/,
        /calculates each stat (?:bonus|penalty) independently/,
        /excluding effects from ?【Phantom】/,
        /does not apply to impassable terrain/,
        /including (?:from )?area-of-effect Specials/,
        /triggers after effects that deal damage as combat begins/,
        /(?:does not apply to|excludes) ?【?Penalty】? effects (?:that are|being) applied at the same time/,
        /neutralizes the first applicable Penalty effects on unit's or ally's list of active effects/,
        /even if foe initiates combat, unit attacks twice/,
        /triggers even if 0 damage is dealt/,
        /cannot exceed (?:the )?foe's maximum Special cooldown/,
        /unit's Atk (?:minus|-) foe's Def or Res/,
        /Higher-scoring opponents will appear/,
        /Stat total calculation excludes any values added by merges and skills/,
        # Divine Veins
        /with 1 HP/,
        /does not affect units with Pass skills or warp effects from structures like camps and fortresses in Rival Domains/,
        /will not reduce foe's HP below 1/,
        /effects that reduce damage "during combat" do not apply/,
        /excluding Røkkr area-of-effect Specials/,
        /including an area-of-effect Special triggered by unit/,
        /including foes dealt 0 damage/,
        /including when dealing damage with (?:a Special triggered before combat|an area-of-effect Special)(?:, in which case X is calculated using HP before Special triggers)?/,
        /This skill grants max of ?【Great Talent】 ?\+\d+(?: for unit and ?【Great Talent】 ?\+\d+ for allies)?/,
        /otherwise, targets ally with highest max (?:HP|Atk|Spd|Def|Res) on player team at start of battle, excluding unit: "at start of battle" excludes increases to (?:HP|Atk|Spd|Def|Res) granted after ally is deployed(?:, such as Legendary Effects, Mythic Effects, Bonus Heroes, Great Talent, etc)?/,
        /calculates damage from staff after combat damage is added/,
        /for effects that grant "unit attacks twice," it means the first and second strikes/,
        /treated as Warp movement/,
        /stacks with similar skills/,
        /calculates each stat bonus and penalty independently/,
        /will not reduce unit's HP below 1/,
        /does not stack even if effect ranges of unit and ally overlap/,
        /max = unit's Special cooldown count value at start of combat/,
        /if another effect that grants action to target ally has been activated at the same time, this effect is also considered to have been triggered/,
        /by any source, including other skills/,
        /when any other such effect triggers, this effect will trigger too/,
        /Spd must be ≥ 25 to make a follow-up attack/,
        /does not apply to Bonus effects being applied at the same time/,
        /neutralizes the first applicable Bonus effects on foe's list of active effects/,
        /Bonus granted to unit even if no allies are adjacent/,
        /This skill is treated as a Rally Assist skill/,
        /neutralizes the first applicable ?【?Penalty】? ?effects on unit's list of active effects/,
        /excluding penalties inflicted at (?:the )?start of (?:the same )?turn/,
        /(?:(?:if the "calculates damage from staff like other weapons" effect is (?:neutralized|not active), )?damage from staff is calculated after combat damage is added)/,
        /even if foe initiates combat/,
        /(?:for )?example[,:]\s.*/,
        /excluding damage dealt to Røkkr/,
        /calculates each stat bonus independently at start of combat/,
        /if unit's stat is highest, unit's stat will decrease/,
        /no effect on Special cooldown counts already at maximum/,
        /does not (?:apply to|convert|neutralize) ?(?:【?Bonus】? ?effects|bonuses)(?: that are)? applied at the same time/,
        /"follow-up attack" normally means only the second strike/,
        /for effects that grant "unit attacks twice," it means the third and fourth strikes/,
        /still inflicts penalty on foe even if foe triggers an effect that neutralizes penalties during combat/,
        /if another effect that grants additional action to unit has been triggered at the same time, this effect is also considered to have been triggered/,
        /does not stack even if effect ranges of unit and target overlap/,
        /including target ally/,
        /excluding stat bonuses/,
        /(?:likewise, )?"follow-up attack" normally means the second strike/,
        /for standard attacks, "first attack" means only the first strike/,
        /Vantage, Desperation, etc/,
        /excludes Bonus effects being applied at the same time/,
        /excluding Bonus effects being granted at the same time/,
        /including damage dealt by Specials before combat/,
        /not affected by movement-obstruction effects from skills/,
        # Foresight Snare
        /These effects? trigger after Aether Raids traps but before Savior/,
        /does not trigger in Pawns of Loki/,
        /except for in Summoner Duels and Pawns of Loki/,
        # Feud
        /excluding unit's/,
        /excluding (?:bonuses granted|penalties inflicted) at the start of the same turn/,
        /excluding target/,
        /includes combat instances unit does not participate in/,
        /battles on player phase and on enemy phase are counted separately/,
        /does not include this current combat instance/,
        /does not neutralize effects from Aether Raid structures or the special slot/,
        /healing does not stack if triggered more than once per combat/,
      ].map(&:source).join('|')})\z/i

      # what a sentence of its own tells: `{ 'rule' => 'reminder', 'text' => <as written> }`
      RULES = /\A(?:#{[
        /While unit (?:lives|survives)(?:, all| and uses) .+ gets? \d(?:\.\d)?x (?:EXP|SP)(?: after combat or after using (?:a )?healing Assist skills?)?/,
        /While unit survives, gets 1\.5x \S+ from a Training Tower map/,
        /If unit is 5★(?:, | and )level 40\b.* treats unit's stats as \d+ in modes like Arena/,
      ].map(&:source).join('|')})\z/i

      # `five or more times grants +7, four times grants +6`, `1 ally grants +8`
      TABLE = /\A(?:(?:(?:and )?\w+ (?:or (?:more|fewer) )?times? grants \+\d+(?:, max)?(?:, |\z))+|.+ (?:grants \+|inflicts -)\d+)\z/i
      # the parts which are only reminders once what they tell is set on the node
      SET = {
        /\A(?:(?:only |triggers |effect |up to |additional action granted (?:and Isolation inflicted )?)*(?:for player's team )?(?:once|twice) per (?:combat|turn|map)(?: only| on player phase and enemy phase)?(?: for the entire map| for player's whole team)?|(?:(?:this effect|effects that can trigger on turn 2(?: onward)?) )?(?:will )?not (?:trigger )?again for [23] turns after triggering(?: and does not trigger when affected by effects of traps in Aether Raids during Canto)?|only applies to first combat per turn when Style is used by unit)\z/i =>
          ->(node, match) { uses?(node, match[0]) },
        /\A(?:triggers only when unit's Range = 1|does not trigger when equipped with an area-of-effect Special|excludes cavalry with Range = 2)\z/i =>
          ->(node, match) { only_if?(node['only_if'], Engage.conditions([match[0]])) },
        # the foes which a Special hits; elsewhere, it can change a count
        /\Aincluding target\z/i => ->(node, _) { node['type'] == 'special_hits' },
        /\ARemaining damage is then reduced further by (?<n>\d+)\z/ => lambda { |node, match|
          Array(node['effects']).any? { |effect| effect.slice('type', 'value') == { 'type' => 'special_twice', 'value' => match[:n].to_i } }
        },
        /\A#{NoteData::AS_SPECIAL}\z/ => ->(node, _) { node['as_special'] },
        Regexp.union(Savior::EXCLUDING, /\A#{Savior::OTHER_SAVIOR}\z/) => ->(node, match) { node['except'] == Savior.exception(match[0]) },
        /\Aexclud(?:es|ing) spaces .+\z/i => ->(node, match) { excluded?(NoteLimits.owner(node), match[0]) },
        Values::LIMITS => ->(node, match) { limit?(NoteLimits.owner(node), Values.limits(match[0])) },
        NoteData::TREATED_AS => lambda { |node, match|
          treated = { 'if' => NoteData.case_condition(match[:case]), 'value' => match[:n].to_i }
          NoteLimits.amounts(NoteLimits.owner(node)).any? { |amount| amount['treated_as'] == treated }
        },
      }.freeze
      DEFINITION = /\b[ABXYZ] ?= |\Acalculates [XYZ] based on /i
      # what `NoteData.variables` reads: the definitions and what completes them, or a table which is the whole note
      DEFINED = Regexp.union(NoteData::VARIABLE, Values::LIMITS, NoteData::CASE_LIMIT, NoteData::TREATED_AS)
      ROWS = Regexp.union(NoteTable::TABLE, TABLE)

      module_function

      def call(parsed)
        NoteData.each_node(parsed) do |node|
          next unless node.is_a?(Hash)

          node['rule'] = 'reminder' if node['rule'] == 'text' && rule?(node['text'])
          node['notes'] = node['notes'].map { |note| read(node, note) } if node['notes'].is_a?(Array)
        end
        parsed
      end

      def rule?(text)
        [RULES, EXPLANATIONS].any? { |pattern| pattern.match?(text.delete_suffix('.')) }
      end

      def read(node, note)
        text = note.is_a?(String) ? note : (note['text'] if note['type'] == 'text')
        return note unless text

        parts = NoteTypes.parts(text).map { |part, _separator| part.delete_suffix('.') }
        { 'type' => reminder?(node, text, parts) ? 'reminder' : 'text', 'text' => text }
      end

      def reminder?(node, text, parts)
        before = parts.take_while { |part| !defines?(part) }
        defined = parts.drop(before.size)
        return false if defined.any? && !stored?(node, text)

        read = [NoteTable::TABLE, Dragonflowers::TABLE].any? { |table| table.match?(text) } ? ROWS : DEFINED
        [*before, *defined.grep_v(read)].all? { |part| known?(node, part) }
      end

      def defines?(part)
        DEFINITION.match?(part) || (TABLE.match?(part) && !EXPLANATIONS.match?(part))
      end

      def known?(node, part)
        return true if EXPLANATIONS.match?(part)

        SET.any? { |pattern, check| (match = pattern.match(part)) && check.call(node, match) }
      end

      # of the whole node, or of its additional action only
      def uses?(node, text)
        uses = NoteData.uses(text)
        clauses = [node, *node['also']]
        nodes = NoteData::ACTION_USES.match?(text) ? [node, *clauses.flat_map { |clause| clause['effects'] }.compact] : [node]
        uses.any? && nodes.any? { |limited| limited.slice('uses', 'uses_per') == uses }
      end

      def only_if?(stored, conditions)
        conditions.any? && (conditions - [stored, *(stored || {})['all']]).empty?
      end

      def excluded?(vein, text)
        spaces = Veins.excluded(text)
        spaces.any? && spaces <= vein && Veins.excluded_rest(text, vein['area']).empty?
      end

      # the variables of the note, with their cases and their limits, are those of the node
      def stored?(node, text)
        variables = NoteData.variables(text)
        # see `NoteData.variable_value`
        values = variables.each_value.flat_map { |definition| definition['cases'] }.map { |entry| entry['value'] }
        return false if values.any? { |value| value.key?('notes') }

        variables.any? && variables.all? { |name, definition| same?(definition, node.dig('variables', name)) }
      end

      # `Partners` has replaced `certain target ally`, which is not understood alone
      def same?(read, stored)
        return true if read == stored
        return read['who'] == 'text' || same_items?(read.sort, stored.sort) if [read, stored].all?(Hash)

        [read, stored].all?(Array) && same_items?(read, stored)
      end

      def same_items?(read, stored)
        read.size == stored.size && read.zip(stored).all? { |pair| same?(*pair) }
      end

      # `difference between stats × 4 (max 40%)`: always so, for the reductions of type `dodge`
      def limit?(effect, limits)
        return true if NoteLimits.amounts(effect).any? { |amount| limits <= amount }

        effect['type'] == 'dodge' && effect['multiplier'].is_a?(Integer) && limits == { 'max' => effect['multiplier'] * 10 }
      end
    end
  end
end
