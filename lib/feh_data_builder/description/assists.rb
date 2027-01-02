# frozen_string_literal: true

module FehDataBuilder
  module Description
    # What the Assist skills do: moves, healing, penalties turned into bonuses.
    module Assists
      # wordings only found in Assist skills => the usual ones
      WORDS = {
        / {2,}/ => ' ',
        # Restore: about the ally of the next sentence
        /\ARestores (\d+) HP\. (?=Neutralizes ally's penalties)/ => 'Restores \1 HP to target ally. ',
        'into bonuses and then neutralizes any' => 'into bonuses and neutralizes any',
        # `Restores HP = 50% of Atk. (Minimum of 8 HP.)`: about the sentence before
        /\. \(Minimum of (\d+) HP\.?\)/ => ' (min \1).',
        /\(min:? (\d+) HP\)/ => '(min \1)',
        /grants the following effects to target ally for 1 turn:\s+(?:grants )?(\S+ and "[^"]+")/ =>
          'grants \1 to target ally for 1 turn.',
        # `Grants Atk+3 and the following status to <target>: "..."`
        /grants (?:(?<stats>[^":]+?),? and )?the following status(?:es)? to (?<target>[^":(]*?target[^":(]*?)(?: for 1 turn)?(?<note> \([^)]*\))?: (?<first>"[^"]+")(?: and (?<second>"[^"]+"))?/i =>
          ->(m) { "grants #{[m[:stats], m[:first], m[:second]].compact.join(' and ').gsub('."', '"')} to #{m[:target]} for 1 turn#{m[:note]}." },
        # the limit in the notes is only about the cooldown
        /(?<if>If a Rally or movement Assist skill is used by unit), grants (?<status>【[^】]+】) and (?<cooldown>Special cooldown count-\d) to (?<to>unit, target ally, and allies [^.()]+?)(?= \(Special cooldown)/ =>
          '\k<if>, grants \k<status> to \k<to>. \k<if>, grants \k<cooldown> to \k<to>',
        ', and afterward, once per turn, grants another action to unit' =>
          ', and grants another action to unit (once per turn)',
        /\bSpecial cooldown(?=[+-]\d)/ => 'Special cooldown count',
        ' or unit and targeting ally once per turn' => ' or unit and targeting ally (once per turn)',
        "through foes' next actions" => 'through their next actions',
        'If used on turn 2 onward, also grants' => 'If used on turn 2 onward, grants',
        'grants unit another action' => 'grants another action to unit',
        # what comes before is another note: it can be a limit
        /\((?<before>[^()]+)[.;] (?=Cannot target an ally with Sing or Dance[.;] This skill treated)/ => '(\k<before>) (',
        'a Rally Assist is used by unit' => 'a Rally Assist skill is used by unit',
      }.freeze

      NO_CHARGE = 'Using this skill has no effect on Special cooldown charge and unit does not gain EXP or SP'
      # how the skill counts, in its notes
      NOTES = {
        /\Acannot target an ally with Sing or Dance\z/i => 'sing_or_dance',
        /\Acannot target an ally with Sing or Dance[.;] this skill treated as Sing or Dance\z/i => 'sing_or_dance',
        /\A#{NO_CHARGE}\z/o => 'no_special_charge',
        /\A#{NO_CHARGE}\. This skill is treated as a Rally Assist skill\z/o => 'rally_without_special_charge',
        /\AThis skill (?:is )?treated as a Rally Assist skill\z/ => 'counts_as_rally',
        /\AThis skill is treated as a movement skill only when movement takes place\z/ => 'counts_as_movement_when_moved',
      }.freeze

      # the words that start one of these effects in a list
      START = /pushes target ally\b|moves target ally\b|converts (?:any )?penalties\b/i

      GRAMMAR = [
        [/\A(?:target ally moves|moves target ally) to opposite side of unit\z/i, ->(_) { move('reposition') }],
        [/\Aunit moves to opposite side of target ally\z/i, ->(_) { move('pivot') }],
        [/\Apushes target ally (?<n>\d) spaces? away\z/i, ->(m) { move('push', 'spaces' => m[:n].to_i) }],
        # the two sentences of Draw Back
        [/\Aunit moves 1 space away from target ally\z/i, ->(_) { move('draw_back') }],
        [/\Aally moves to unit's previous space\z/i, ->(_) { move('follow') }],
        [/\Aunit and target ally swap HP\z/i, ->(_) { { 'type' => 'swap_hp' } }],
        [/\Aunit loses (?<n>\d+) HP but cannot go below 1\z/i,
         ->(m) { { 'type' => 'fixed_damage', 'value' => m[:n].to_i, 'target' => { 'who' => 'unit' } } },],
        [/\Areduces unit's HP by amount restored\z/i, ->(_) { { 'type' => 'lose_restored_hp' } }],
        [/\Aconverts (?:any )?penalties on target(?: ally)? into bonuses\z/i,
         ->(_) { { 'type' => 'penalties_to_bonuses', 'target' => { 'who' => 'target_ally' } } },],
        [/\Aneutralizes any ?【?Penalty】? ?that remains\z/i, ->(_) { neutralize('penalty_effects') }],
        [/\Aneutralizes (?:target )?ally's penalties \([^)]*\) and negative status effects \([^)]*\) that last through ally's next action\z/i,
         ->(_) { neutralize('penalty_effects') },],
        [/\Aif target's HP is ≤ 50%, the lower the target's HP, the more HP is restored(?: \(min (?<min>\d+)\))?\z/i,
         ->(m) { { 'type' => 'rehabilitate', 'min' => m[:min]&.to_i, 'target' => { 'who' => 'target_ally' } }.compact },],
        [/\Arestores HP to (?<target>unit|target) = (?<expr>.+)\z/i, ->(m) { heal(m[:expr], m[:target]) }],
        [/\Arestores HP = (?<expr>.+?)(?: to (?<target>target ally|target|unit))?\z/i,
         ->(m) { heal(m[:expr], m[:target] || 'target ally') },],
      ].freeze

      module_function

      def normalize(text)
        WORDS.reduce(text) do |result, (from, to)|
          to.is_a?(Proc) ? result.gsub(from) { to.call(::Regexp.last_match) } : result.gsub(from, to)
        end
      end

      # => the type of a note, or nil
      def note(text)
        NOTES.find { |pattern, _type| text.delete_suffix('.').match?(pattern) }&.last
      end

      def parse(text)
        GRAMMAR.each do |pattern, builder|
          match = pattern.match(text)
          node = match && builder.call(match)
          return node if node
        end
        nil
      end

      def move(kind, more = {})
        { 'type' => 'assist_move', 'kind' => kind, **more }
      end

      def neutralize(what)
        { 'type' => 'neutralize', 'what' => what, 'who' => 'target_ally' }
      end

      # nil when the amount is not understood
      def heal(expr, target)
        expr = expr.gsub(/ ([+-])(?=\d)/, ' \1 ').gsub(/% of (?=Atk)/, "% of unit's ")
        value = Values.parse(expr)
        { 'type' => 'heal', 'value' => value, 'target' => Targets.parse(target) } if value['formula']
      end
    end
  end
end
