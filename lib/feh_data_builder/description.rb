# frozen_string_literal: true

module FehDataBuilder
  # Structured reading of the in-game English skill descriptions (`MSID_H_*`).
  #
  # Each sentence becomes a node with its timing, its conditions and its effects:
  #
  #   If unit initiates combat, grants Atk+6 to unit during combat.
  #   => { 'if' => { 'type' => 'initiates', 'who' => 'unit' },
  #        'effects' => [{ 'type' => 'grant', 'items' => [{ 'stats' => ['atk'], 'value' => 6 }],
  #                        'target' => { 'who' => 'unit' } }],
  #        'scope' => 'combat' }
  #
  # Whatever is not understood stays as `{ 'type' => 'text', 'text' => ... }`, so nothing is lost.
  module Description
    PLAYER_PHASE = 'After start-of-turn effects trigger on player phase'
    AFTER_ACTION = 'After unit acts (if Canto triggers, after Canto)'
    TIMINGS = {
      "#{PLAYER_PHASE}, and after start-of-turn effects trigger on enemy phase (except for in Summoner Duels)" =>
        'after_start_of_phase',
      "#{PLAYER_PHASE} or enemy phase" => 'after_start_of_phase',
      PLAYER_PHASE => 'after_start_of_turn',
      'After start-of-turn effects trigger on enemy phase' => 'after_start_of_enemy_phase',
      "After start-of-turn skills trigger on unit's player phase" => 'after_start_of_turn',
      'After start-of-turn skills trigger, also on turn 1 of enemy phase if defending in Aether Raids' =>
        'after_start_of_turn_or_raid_defense',
      'After start-of-turn skills trigger' => 'after_start_of_turn',
      "After any combat of unit's team" => 'after_team_combat',
      'At start of turn, at start of enemy phase (except for in Summoner Duels), and after combat' =>
        'start_of_phase_and_after_combat',
      'At start of turn, and at start of enemy phase (except for in Summoner Duels)' => 'start_of_phase',
      'At start of turn (except for in Pawns of Loki) and at start of enemy phase (except for in Summoner Duels and ' \
      'Pawns of Loki)' => 'start_of_phase',
      'At start of turn, and after unit acts (if Canto triggers, after Canto)' => 'start_of_turn_and_after_action',
      'At start of turn and after unit acts (if Canto triggers, after Canto)' => 'start_of_turn_and_after_action',
      'At start of turn and after unit acts' => 'start_of_turn_and_after_action',
      'At start of turn, and after unit acts' => 'start_of_turn_and_after_action',
      'At start of turn or after unit acts (if Canto triggers, after Canto)' => 'start_of_turn_and_after_action',
      'At start of turn or after unit acts or triggers Canto' => 'start_of_turn_and_after_action',
      "#{AFTER_ACTION} or, if defending in Aether Raids, at the start of enemy phase" =>
        'after_action_or_raid_defense',
      'After unit acts (if Canto triggers, then after unit acts and again after unit moves with Canto)' =>
        'after_action_and_canto',
      AFTER_ACTION => 'after_action',
      'After unit acts without entering combat' => 'after_action_without_combat',
      'After Canto (including cases where action is ended due to Canto Control)' => 'after_canto',
      'After Canto' => 'after_canto',
      'After ally is defeated in combat initiated by foe' => 'ally_defeated',
      'After unit or ally defeats a foe in combat they initiate' => 'foe_defeated',
      'After ally acts' => 'ally_acts',
      "After ally's combat" => 'after_ally_combat',
      'After unit acts' => 'after_action',
      'At start of every third turn' => 'start_of_every_third_turn',
      'At the start of every third turn' => 'start_of_every_third_turn',
      'At the start of every fourth turn' => 'start_of_every_fourth_turn',
      'At start of odd-numbered turns' => 'start_of_odd_turn',
      'At start of even-numbered turns' => 'start_of_even_turn',
      'At the start of turn 1' => 'start_of_turn_1',
      'At start of turn 1' => 'start_of_turn_1',
      'At start of turn 3 and all later turns' => 'start_of_turn_3_onward',
      'At start of turn' => 'start_of_turn',
      'At the start of turn' => 'start_of_turn',
      'At start of player phase or enemy phase, and after unit acts (if Canto triggers, after Canto)' =>
        'start_of_phase_and_after_action',
      'At start of player phase or enemy phase (except for in Summoner Duels)' => 'start_of_phase',
      'At start of player phase or enemy phase' => 'start_of_phase',
      'At start of player phase or, if defending in Aether Raids, at the start of turn 1 of enemy phase' =>
        'start_of_player_phase_or_raid_defense',
      'At start of player phase' => 'start_of_player_phase',
      'At start of enemy phase (except for in Pawns of Loki)' => 'start_of_enemy_phase',
      'At start of enemy phase' => 'start_of_enemy_phase',
      'At the start of enemy phase' => 'start_of_enemy_phase',
      'At start of combat' => 'start_of_combat',
      'After combat' => 'after_combat',
      'During combat' => 'combat',
      'When Special triggers' => 'special_triggers',
      'Before combat this unit initiates' => 'before_combat',
    }.freeze
    TIMING = /\A(?<timing>#{Regexp.union(TIMINGS.keys).source}), /i
    # a timing that follows the conditions: `If unit's HP = 100%, when Canto triggers, ...`
    LATE_TIMINGS = {
      'after combat' => 'after_combat', 'when Canto triggers' => 'canto_triggers',
      'when Special triggers' => 'special_triggers', 'at start of combat' => 'start_of_combat',
      'during combat' => 'combat', 'before combat this unit initiates' => 'before_combat',
      'at start of turn' => 'start_of_turn',
      'after unit acts (if Canto triggers, after Canto)' => 'after_action',
    }.freeze
    LATE_TIMING = /, (?<timing>#{Regexp.union(LATE_TIMINGS.keys)})\z/
    # `For unit and allies within 2 spaces of unit, <effects>`
    FOR_TARGET = /\A[Ff]or (?<target>[^,]+), /
    SCOPES = {
      'during combat' => 'combat',
      'during their combat' => 'combat',
      'through its next action' => 'next_action',
      'through their next actions' => 'next_action',
      'through their next action' => 'next_action',
      'before their first attack' => 'before_first_attack',
      'for 1 turn' => 'turn',
      'after combat' => 'after_combat',
    }.freeze
    SCOPE = /(?: |(?<=】))(?<!during or )(?<scope>#{Regexp.union(SCOPES.keys)})\z/
    NOTES = {
      'Only highest value applied. Does not stack.' => 'no_stack',
      'only highest value applied; does not stack' => 'no_stack',
      'That turn only.' => 'that_turn',
      'For 1 turn.' => 'that_turn',
      'Excludes unit.' => 'excludes_unit',
      'Does not trigger in Pawns of Loki.' => 'not_in_pawns_of_loki',
    }.freeze

    # explanation sentences repeated by many skills: { sentence => code }
    RULES = {
      "A unit's Style is only active when that unit is taking an action" => 'style_active_on_action',
      'Style use is disabled when unit is deployed using Pair Up or when unit is equipped with multiple skills ' \
      'that have a Style' => 'style_disabled_with_pair_up',
      'This Style can be used only once per turn' => 'style_once_per_turn',
      'Savior will not trigger if ally is on terrain that unit cannot move to or if multiple units are able to use ' \
      'Savior during the same combat' => 'savior_restrictions',
      'If Savior triggers, after-combat movement effects do not occur' => 'savior_no_movement_effects',
      'After-combat movement effects do not occur' => 'no_movement_effects',
      'The distance of the movement is the remaining movement the unit had before the actions listed above+1' =>
        'canto_remaining_plus_1',
      'Calculates damage from staff like other weapons' => 'staff_full_damage',
      'This skill is treated as a Rally Assist skill' => 'counts_as_rally',
      'This skill is treated as a movement skill only when movement takes place' => 'counts_as_movement_when_moved',
      'If ally cannot move to the target space (if another ally or foe is occupying the space), ally will not move' =>
        'move_if_free',
      'If an ally cannot move to the target space (if another ally or foe is occupying the space) ally will not move' =>
        'move_if_free',
      'If unit or ally cannot move to the target space (if another ally or foe is occupying the space), unit and ' \
      'ally will not move' => 'move_if_free',
      'Range = 2' => 'range_2',
      "Skill effect's Range is treated as the unit's Range prior to using this Style" => 'style_range_from_unit',
      'Only highest value applied; does not stack' => 'no_stack',
      'Resets at end of combat' => 'resets_after_combat',
      'Once used, Duo Skill cannot be activated again right away' => 'duo_cooldown',
      'Once used, Harmonized Skill cannot be activated again right away' => 'duo_cooldown',
      'Once used, this Style cannot be used for two turns' => 'style_cooldown_2_turns',
      'Does not trigger in Pawns of Loki' => 'not_in_pawns_of_loki',
      'Does not trigger when affected by effects of Foresight Snare or traps in Aether Raids' => 'not_with_traps',
      'Cadenza can be used only once per turn for player team in Summoner Duels' => 'cadenza_once_per_turn',
      'Equipping this skill counts as equipping a Sing or Dance skill' => 'counts_as_refresh_skill',
      'Enables the Re-Act feature in Arena or Aether Raids' => 're_act',
      'Granted only if number of that ally\'s movement type on current team ≤ 2' => 'movement_type_limit',
      'Grants a status that can trigger certain skill effects to unit' => 'marker_status',
      'This status cannot be granted to Heroes with Sing or Dance' => 'not_on_refreshers',
      'While unit lives, unit gets 2× SP after combat or after using an Assist skill' => 'double_sp',
    }.freeze
    # sentences that explain the rules of a status or a mode, kept as is
    RULE = /\A#{Regexp.union(
      'Cannot move through spaces within', 'Unit suffers a counterattack if any', "Unit's negative effects that last",
      'Once used, ', 'If unit is 5★',
      'Does not trigger', 'Effect cannot be triggered', 'If unit uses Cadenza', "Unit's space before movement",
      'Unit cannot move, ', 'When a foe triggers both', 'Using this skill has no effect', 'While unit lives',
      'While unit survives',
    )}/

    module_function

    # => { 'body' => [[sentence, ...], ...], 'glossary' => { term => [sentence, ...] } }
    def parse(text)
      # the values of `grants effects based on the total value of bonuses...:` come after an empty line
      segments = Text.segment(text.gsub(/:\s*\n\s*\n(?=If value ≥)/, ":\n"))
      parsed = {
        'body' => segments[:body].map { |paragraph| paragraph(paragraph) },
        'glossary' => segments[:glossary].to_h { |term, text| [term, definition(term, text)] },
      }
      Reminders.call(NoteTypes.call(Cadenza.call(NoteData.call(Those.call(Typing.call(Scopes.call(parsed)))))))
    end

    def definition(term, text)
      return Veins.definition(text) { |own| paragraph(own) } if term.start_with?('Divine Vein')

      paragraph(Statuses.normalize(text))
    end

    STYLE_FRAME = /^―{2,}(?: (?<name>.+?) ―{2,})?$/

    # A paragraph; a Style frame (`――― Astra Storm Style ―――` ... `――――――`) becomes one node.
    # a new condition, not one more: a unit never has both
    DISADVANTAGE = /, and (?=if unit has weapon-triangle disadvantage)/

    def paragraph(text)
      wordings = [
        Raids, Remainders, OnMap, Synonyms, Equivalents, Paraphrases, Expressions, Idioms, Restatements, Rewordings,
        Variants, Uniques, Phrasings,
        Styles, Assists, AfterCombat, Savior, Partners, Engage, Duo, Cadenza, Refines, Lists, Groups,
      ]
      text = wordings.reduce(text) { |result, wording| wording.normalize(result) }
      text = text.gsub(DISADVANTAGE, '. ').gsub('. if unit has weapon', '. If unit has weapon')
      return sentences(text) unless text.match?(STYLE_FRAME)

      before, name, inside, after = text.split(STYLE_FRAME, 3).then { |head, _rest| [head, *rest_frame(text)] }
      before, node = Styles.intro(before.to_s.strip.gsub(/\s*\n\s*/, ' '))
      [*paragraph(before), { 'style' => name, **node, 'body' => paragraph(inside.to_s.strip) },
       *paragraph(after.to_s.strip),]
    end

    def sentences(text)
      Text.sentences(text).flat_map { |part| after_note(part) }.map { |part| sentence(part) }
    end

    # `... unit survives with 1 HP. (Once per combat.) Effect:【Dagger 7】`: the note is about the sentence before it
    def after_note(text)
      close = Text.closing_paren(text) if text.start_with?('(')
      rest = close ? text[(close + 1)..].strip.delete_prefix('.').strip : ''
      rest.empty? ? [text] : [text[0..close], *after_note(rest)]
    end

    def rest_frame(text)
      open = STYLE_FRAME.match(text)
      close = STYLE_FRAME.match(text, open.end(0))
      return [open[:name], open.post_match, ''] unless close

      [open[:name], text[open.end(0)...close.begin(0)], close.post_match]
    end

    def sentence(text)
      body = text.delete_suffix('.')
      return { 'notes' => [note(body[1...-1])] } if body.start_with?('(') && Text.matching_open(body)&.zero?

      style = Styles.sentence(body)
      return style if style

      return { 'rule' => 'text', 'text' => body } if body.match?(RULE) && !RULES.key?(body)
      return gain(body) if body.match?(GAIN)

      known = Duo.sentence(body)
      return known if known

      body, notes = split_notes(body)
      node = RULES.key?(body.sub(' + 1', '+1')) ? { 'rule' => RULES[body.sub(' + 1', '+1')] } : clause(body)
      own_notes(node, notes.map { |group| note(group) }) if notes.any?
      node
    end

    ONCE_PER_COMBAT = /\b(?:once|twice) per combat\b/

    # `once per combat`, at the end of a sentence, is about its last clause only
    def own_notes(node, notes)
      last, all = notes.partition { |note| of_last_clause?(node, note) }
      node['notes'] = all if all.any?
      (node['also'].last['notes'] ||= []).concat(last) if last.any?
    end

    # and so is `once per turn`, when that clause is the only one to give another action
    def of_last_clause?(node, note)
      return false unless node['also']
      return true if note['text']&.match?(ONCE_PER_COMBAT)

      note['text']&.casecmp?('once per turn') && another_action?(node['also'].last) &&
        [node, *node['also'][...-1]].none? { |clause| another_action?(clause) }
    end

    def another_action?(clause) = clause['effects']&.any? { |effect| effect['type'] == 'another_action' }

    # `Allies within 2 spaces gain: "<sentences>"`: a skill given to other units
    GAIN = /\A(?<target>[A-Z][^:"]+?) gains?: "(?<skill>.+)"\z/

    def gain(text)
      match = GAIN.match(text)
      { 'gain' => Targets.parse(match[:target].sub(/\A./, &:downcase)),
        'skill' => sentences(match[:skill]), }
    end

    # the clauses joined in a sentence: `, and also, `, `, and if ...`, `, and when ...`, `; if ...`
    ALSO = /, and also, |,? and (?=if[ 【]|when |after combat, |at start of combat, )|; (?=if )/

    # written with and without its commas
    RAID = 'if defending in Aether Raids, at the start of enemy phase'
    RAID_DEFENSE = /(?<=\A#{Regexp.escape(AFTER_ACTION)}),? or,? #{RAID}, /

    # `[At start of combat, ][if <conditions>, ]<effects>[, and also, <clause>]`
    def clause(text)
      node = {}
      text = text.sub(RAID_DEFENSE, " or, #{RAID}, ")
      if (match = TIMING.match(text))
        node['timing'] = TIMINGS.fetch(TIMINGS.keys.find { |key| key.casecmp?(match[:timing]) })
        text = match.post_match
      end
      if (match = FOR_TARGET.match(text))
        node['for'] = Targets.parse(match[:target])
        text = match.post_match
      end
      condition, text = split_condition(text)
      node['if'] = condition(condition, node) if condition
      text, *also = join_conditions(Text.split_top_level(text, ALSO))
      node['effects'] = effects(text, node)
      # `if unit's HP < 70% when Special triggers`: all of it happens then
      if node.dig('if', 'at') == 'special_triggers'
        node['effects'].each { |effect| effect['timing'] ||= 'special_triggers' }
      end
      node['also'] = also.map { |part| clause(part) } if also.any?
      node
    end

    # `and if <condition>, and if <condition>, <effects>`: one clause
    def join_conditions(parts)
      parts.each_with_object([]) do |part, joined|
        alone = joined.size > 1 && joined.last.start_with?('if ') && split_condition(joined.last).first.nil?
        alone ? joined.last << ", and #{part}" : joined << part.dup
      end
    end

    # `unit's HP ≥ 25% at start of combat, after combat, if unit attacked`: a timing between two conditions
    def condition(text, node)
      if (late = LATE_TIMING.match(text))
        node['timing'] ||= LATE_TIMINGS.fetch(late[:timing])
        return Conditions.parse(late.pre_match)
      end
      if (middle = /, (?<timing>#{Regexp.union(LATE_TIMINGS.keys).source}), if (?<rest>.+)\z/.match(text))
        node['timing'] ||= LATE_TIMINGS.fetch(middle[:timing])
        return { 'all' => [Conditions.parse(middle.pre_match), Conditions.parse(middle[:rest])] }
      end
      Conditions.parse(text)
    end

    def split_condition(text)
      return [nil, text] unless text.match?(/\A(?:If|if|When|when)(?: |(?=【))/)

      Text.each_top_level_match(text, /, /) do |match|
        rest = match.post_match
        return [text[text[/\A\w+ ?/].size...match.begin(0)], rest] if rest.match?(/\A#{Vocabulary::EFFECT_START}/o)
      end
      [nil, text]
    end

    # one verb for the follow-ups and the Special charge
    FOLLOW_UPS_AND_CHARGE = /
      (?<=effects\ that\ guarantee\ foe's\ follow-up\ attacks),\ (?<prevent>prevent\ unit's\ follow-up\ attacks),
      \ (?<grant>grant\ "Special\ cooldown\ charge\ \+X"\ to\ foe),
    /x

    # `grants Special cooldown count-1 to unit before ... and Special cooldown count-1 to unit before ...`
    SECOND_COUNT = /(?<=grants )(?<first>.+?) and (?=Special cooldown count-\S+ (?:to|before) )/

    # `inflicts the following status on foe through its next action: "..."`
    FOLLOWING = /\A(?<verb>grants|inflicts) the following status(?:es)? (?<rest>[to]\w [^:"]+): "(?<effect>[^"]+)"\z/i

    # A scope ending a part of the list also covers the parts before it that have none
    # (`grants Atk+6 to unit and inflicts Atk-6 on foe during combat, neutralizes ...`);
    # a scope ending the whole list is the scope of the clause.
    # (`grants Atk+5 to unit and inflicts penalty on each of those stats = ...`)
    THOSE_STATS = /\A(?<verb>inflicts|grants) (?<kind>penalty|bonus) (?:on|to) each of those stats(?= = )/

    def effects(text, node)
      text = text.gsub(SECOND_COUNT, '\k<first> and grants ')
      text = text.gsub(/(?:unit|foe|ally)'s first follow-up(?= during|, )/, '\0 attack')
      # `applies【Divine Vein (Icicle)】to ..., and【Divine Vein (Vert)】to ...`
      text = text.gsub(/, and ?(?=【Divine Vein)/, ', and applies ')
      text = text.gsub(FOLLOW_UPS_AND_CHARGE, ' and \k<prevent> and neutralizes effects that \k<grant>')
      parts = Text.split_top_level(text, /,? and (?=#{Vocabulary::EFFECT_START})|, (?=#{Vocabulary::EFFECT_START})/o)
      unscoped = []
      nodes = parts.map.with_index do |part, index|
        part = name_stats(part, parts[index - 1]) if index.positive?
        effect, scope = effect(part)
        if scope && index == parts.size - 1
          node['scope'] = scope
        elsif scope
          (unscoped << effect).each { |earlier| earlier['scope'] = scope }
          unscoped = []
          next effect
        end
        unscoped << effect
        effect
      end
      keep_in_combat(nodes, node)
      share_before(nodes)
    end

    # `neutralizes effects that prevent unit's follow-up attacks and restores 10 HP to unit after combat`: only the
    # last effect can be after combat
    ONLY_IN_COMBAT = %w[
      follow_up prevent_follow_up damage damage_reduction precombat_damage special_reduction_uses
    ].freeze

    def keep_in_combat(nodes, node)
      return unless node['scope'] == 'after_combat' && nodes.size > 1

      nodes.each do |effect|
        in_combat = ONLY_IN_COMBAT.include?(effect['type']) || effect['what'].to_s.include?('follow_up')
        effect['scope'] ||= 'combat' if in_combat
      end
    end

    # `grants Special cooldown count-2 to unit and inflicts Special cooldown count+2 on foe before unit's first attack`
    def share_before(nodes)
      nodes.each_cons(2) do |node, after|
        next unless [node, after].all? { |effect| effect['type'] == 'cooldown_count' } && after['before']

        node['before'] ||= after['before'] unless node['scope']
      end
      nodes
    end

    # `inflicts Atk/Spd-5 on foe and inflicts penalty on each of those stats = ...`: the stats of the part before
    def name_stats(part, previous)
      stats = previous[/#{Vocabulary::STATS}(?=[+-])/o]
      return part unless stats && part.match?(THOSE_STATS)

      whose = previous[/ (?:on|to) (?<who>unit|foe)(?: during combat)?\z/, :who]
      whose ? part.sub(THOSE_STATS, "\\k<verb> \\k<kind> on #{whose}'s #{stats}") : part
    end

    # => [effect, scope or nil]
    # A status definition can end with two scopes (`inflicts Atk-X on unit during combat (X = ...) through its next
    # action`): the moment (`during combat`, `after combat`) is its scope, the other its `duration`.
    # the most precise moment first: `before their first attack during combat`
    MOMENT_SCOPES = %w[before_first_attack after_combat combat].freeze

    def effect(part)
      if (match = FOLLOWING.match(part))
        return effect("#{match[:verb]} \"#{match[:effect]}\" #{match[:rest]}")
      end

      vein = Veins.parse(part)
      return vein if vein

      scopes = []
      part = strip_scopes(part, scopes)
      part, notes = split_notes(part)
      part = strip_scopes(part, scopes)
      effect = split_condition(part).first ? clause(part) : Effects.parse(part)
      effect['notes'] = notes.map { |group| note(group) } if notes.any?
      scope = MOMENT_SCOPES.find { |kind| scopes.include?(kind) } || scopes.last
      effect['duration'] = (scopes - [scope]).first if scopes.uniq.size > 1
      [effect, scope]
    end

    # removes the scopes ending `part`, adds them to `scopes` (outermost first)
    def strip_scopes(part, scopes)
      while (match = SCOPE.match(part))
        scopes << SCOPES.fetch(match[:scope])
        part = match.pre_match
      end
      part
    end

    AMOUNT_NOTE = /\A(?:max|min):? \+?\d+%?(?:; excluding stat (?:bonuses|penalties))?\z/

    # Trailing parenthesized notes, except the one of `Accelerates Special trigger (cooldown count-1)`.
    def split_notes(text)
      body, notes = Text.strip_trailing_groups(text)
      body = "#{body} (#{notes.shift[/\Acooldown count[+-]\d+/]})" if body.end_with?('Special trigger') && notes.any?
      # `(max 14)` belongs to the formula it ends
      body = "#{body} (#{notes.shift})" while notes.first&.match?(AMOUNT_NOTE)
      [body, notes]
    end

    def note(text)
      return { 'type' => NOTES[text] } if NOTES.key?(text)

      assist = Assists.note(text)
      return { 'type' => assist } if assist

      return { 'type' => 'divine_vein_rules' } if text.start_with?('Divine Vein effects do not stack; ')

      { 'type' => 'text', 'text' => text }
    end
  end
end
