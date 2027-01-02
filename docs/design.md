# Skill effect model: design

This repo turns the skills of Fire Emblem Heroes into a typed, executable model of their effects. It reads a checkout
of [feh-assets-json](https://github.com/matxx/feh-assets-json) and writes `skill-effects.json`.

Two programs consume the model:

- the **renderer** of short descriptions (bullet lists with icons), shown in feh-peeler;
- the **combat engine** (`feh-battle-simulator`, TypeScript), which takes two teams, their skills and their positions
  on a map, and computes every bonus, penalty and the course of a combat, without typing buffs by hand.

## Sources

- **Text**: the official English description of each skill, `MSID_H_<skill>` in `files/assets/USEN/Message/Data/`.
  It is the only full source of the logic: most recent skills are coded in the game program, not in the data.
- **Records**: `files/assets/Common/SRPG/Skill/`. Their fields (`stats`, `combat_buffs`, `skill_params`,
  `limit1_params`…) hold most numbers of the text. They check what the parser reads, and give the numbers of skills
  whose text is generic.
- The text is parsed once per distinct description (4,911 for 10,152 skills), then attached to every skill using it.

## Principles

1. **Closed vocabulary.** Every node has a `type` from a fixed list, with typed fields. A node the engine does not
   know makes the skill not executable; it is never guessed.
2. **Text is a fallback for display only.** A part the parser does not understand stays as `{"type": "text"}`. The
   renderer shows it; the engine marks the skill `executable: false`.
3. **Implement types, not skills.** The engine implements each effect type once. A new skill written with known
   phrases works without code.
4. **Checked numbers.** Every number read in the text is looked up in the record; `check` counts the ones found.
5. **Published in any order.** The engine lists the types, fields and values it knows, and reports a sentence with
   anything else instead of executing it: adding or renaming them is safe, the skill is only not executed until the
   engine is updated. Two changes are not safe, because the engine cannot see them:
   - never change the meaning of an existing type, field or value: give it another name;
   - never change the shape of `skill-effects.min.json` itself (`definitions`, `effects`, `skills`): write a second file.

## Output

```json
{
  "schema": 1,
  "skills": {
    "SID_...": {
      "description": "MSID_H_...",
      "effects": [ <Clause> ],
      "glossary": { "Potent Follow X%": [ <Clause> ] },
      "simplified": "- if {unit}{initiates} or {foe} HP ≥ 75%:\n  - ...",
      "executable": true,
      "unknown": [],
      "check": { "checked": 8, "found": 8, "missing": [] }
    }
  }
}
```

`unknown` lists the text parts not understood; `executable` is true when it is empty.

## Clause

A sentence of the description is one clause, or several joined by "and also".

```json
{
  "when": <Trigger>,
  "if": <Condition>,
  "for": <Target>,
  "effects": [ <Effect> ],
  "scope": "combat",
  "notes": [ <Note> ]
}
```

- `when`: when the clause is evaluated. Default `combat` for combat skills.
- `if`: an optional condition tree.
- `for`: who the clause speaks for ("For allies within 2 spaces, …"); default `unit`.
- `scope`: how long the effects last.
- Effects may hold nested clauses (`"type": "clause"`) for conditions inside an effect list.

## Triggers (`when`)

| Type | Text |
| --- | --- |
| `turn_start` | At start of turn |
| `turn_start_odd`, `turn_start_even`, `turn_start_n` | At start of odd/even turns, of turn 1 |
| `enemy_phase_start` | At start of enemy phase |
| `start_of_phase_and_after_action` | At start of player phase or enemy phase, and after unit acts (if Canto triggers, after Canto) |
| `start_of_phase_and_after_combat` | At start of player phase or enemy phase, and after combat |
| `start_of_turn_3_onward` | At start of turn 3 and all later turns |
| `after_action` | after unit acts (if Canto triggers, after Canto) |
| `combat_start` | At start of combat (stats known before combat) |
| `combat` | during combat (default) |
| `before_first_attack` | before unit's first attack |
| `per_attack` | per attack / when unit deals damage |
| `after_combat` | After combat |
| `after_start_of_turn`, `after_start_of_phase`, `after_start_of_enemy_phase` | After start-of-turn skills trigger |
| `after_start_of_turn_or_raid_defense` | the same, and on turn 1 of enemy phase when defending in Aether Raids |
| `after_team_combat` | after any combat of the team of the unit, even when the unit is defeated in it |
| `ally_defeated`, `foe_defeated` | After an ally is defeated in a combat initiated by a foe; after unit or an ally defeats a foe in a combat they initiate |
| `ally_acts` | After an ally takes its action; `target_ally` is this ally |
| `after_ally_combat` | After ally's combat; `that_ally` is this ally |
| `assist_used` | If unit uses an Assist skill… |
| `special_triggered` | when Special triggers |
| `movement` | movement phase (Pass, Obstruct, warp) |
| `passive` | always on (stats, effective against, cannot be…) |

## Scopes

`combat`, `next_action` ("through its next action"), `one_turn`, `enemy_phase`, `permanent`.

## Conditions (`if`)

A tree of `all`, `any`, `not`, and atoms:

| Type | Fields | Text |
| --- | --- | --- |
| `initiates` | `who` | unit initiates combat |
| `hp_percent` | `who`, `op`, `value` | foe's HP ≥ 75% |
| `hp_full` | `who` | at full HP |
| `stat_compare` | `left`, `right`, `stat`, `op`, `delta` | unit's Spd > foe's Spd + 5 |
| `allies_within` | `who`, `distance`, `count` | unit is within 2 spaces of an ally |
| `foes_within` | `who`, `distance`, `count` | foes within 3 spaces of unit ≥ 2 |
| `in_area` | `area`, `count` | foes in 3 rows or 3 columns centered on unit |
| `status_active` | `who`, `status` | 【Bonus】 or 【Penalty】 is active on foe |
| `weapon` | `who`, `weapon`, `range`, `move` | foe uses bow, magic, ranged, flier… |
| `turn` | `op`, `value` / `parity` | turn ≤ 3, odd turns |
| `special_ready` | `who` | Special cooldown is at its maximum value… |
| `assist_used` | `who`, `assist` | unit uses Rally, Movement Assist |
| `potent_check` | `delta` | decreasing the Spd difference necessary to make a follow-up attack by 25… |
| `canto_triggered` | | if Canto triggers |
| `attacked_this_turn` | `who` | unit attacked in this turn |
| `count_compare` | `count`, `op`, `value` | number of allies within 2 spaces ≥ number of foes |
| `transformed` | `who` | unit is transformed |
| `near_support` | `within` | unit is within 2 spaces of support partner |
| `support_on_map` | `negated`, `rank` (`S+`) | unit is on a team with unit's support partner |
| `near_support_pair` | `within` (none: anywhere) | unit is within 3 spaces of two allies in a support-partner pair |
| `distance` | `spaces`, `op` (none: `=`) | the number of spaces from unit's space to foe's space ≥ 4 |
| `aoe_special` | `who`, `negated` | equipped with an area-of-effect Special |
| `foe_attacks_ally` | `within`, and `weapons` or `range` (a number, or `unit`: the one of unit) | a foe uses … and initiates combat against an ally within 2 spaces of unit |
| `savior` | `who` (`unit`, `foe`, `any`), `negated` | unit triggers Savior |
| `dragonflowers` | `who`, `op`, `value` | unit has been enhanced using Dragonflowers three or more times |
| `any_ally_hp` | `op`, `value` | an ally's HP ≤ 80%; `that_ally` is then this ally |
| `stat_sum_compare` | `who`, `stats`, `op`, `other`, `other_stats`, `plus` | unit's Def+Res ≥ foe's Def+Res |
| `near_terrain` | `who` (`unit`, `unit_or_foe`), `within`, `terrain` (`vein`, `difficult`, `defensive`, `impassable`) | any space within 2 spaces of unit has a Divine Vein effect applied or counts as difficult terrain |
| `near_structure` | `who`, `within` | unit is within 2 spaces of a structure that a foe can destroy |
| `on_vein` | `who`, `vein`, `by` (`unit`: applied by its team), `negated` | unit is in a space where a Divine Vein effect is applied |
| `no_vein` | `veins` | there is no 【Divine Vein (Ice)】 currently applied by unit or allies |
| `entered_combat_this_turn` | `who`, `negated` | unit has already entered combat during the current turn |
| `duo_used` | | Duo Skill has already been used |
| `first_combat_of_turn` | `who`, `by`, `count` (2: the first or second one), `within`: among those against a foe at most this many spaces away | it is unit's first combat initiated by foe this turn |
| `spaces_moved` | `who`, `op`, `value` | number of spaces from start position to end position of unit ≥ 2 |
| `color` | `who`, `color` | foe is red |
| `assist_equipped` | `who`, `kinds`, `negated` | unit has Sing or Dance equipped |
| `adjacent_allies` | `op`, `value`, `other_than` (classes which do not count) | number of adjacent allies other than beast or dragon allies ≤ 2 |
| `acted_this_turn` | `who` | unit has already acted at least once on the current turn, even if it can act again |
| `same_hp_parity` | | unit's and foe's HP are both odd or both even numbers |
| `first_combat_against` | `who`, `kinds` | it is unit's first combat this turn against such a foe, among those initiated by the same side |
| `used_on_map` | | the effect of this skill limited to once per map has already been triggered |
| `survived_by_skill` | `who` | this skill kept unit at 1 HP during this combat |
| `would_die` | `who` | foe would reduce unit's HP to 0. "Unit's HP > 1" is not written: always true for `survive` |
| `can_trigger_special` | `who`, `on` (`defense`: with the attack of the foe) | unit's attack can trigger unit's Special; foe's attack can trigger unit's Special |
| `can_attack` | `who` | unit can attack during combat |
| `times_acted` | `op`, `value` | the number of times unit has acted on the current turn ≤ 2, without Canto |
| `ally_assist_used` | `kinds`, `status` | a Rally or movement Assist is used by an ally (not unit) with 【Divine Nectar】; `that_ally` is then this ally |
| `support_hp` | `op`, `value` | support partner's HP ≤ 99% |
| `near_target` | `target`, `within` or `rows` | certain target ally is within 3 rows or 3 columns centered on unit |
| `has_penalties` | `who`, `stats` | penalty is active on foe's Atk or Res |
| `in_area_special` | | the damage is the one of an area-of-effect Special |
| `other_savior_equipped` | | unit is equipped with "Savior" effects other than 【P Save】 |
| `uses_left` | `timing`, `uses` | the effect of this skill at this moment can still trigger this turn |
| `no_defeat_this_phase` | | none of the units on player team have been defeated on the current turn |
| `can_transform` | | unit's conditions for transforming are met |
| `cadenza` | `who`, `negated` | unit has triggered 【Cadenza】: this combat is one |
| `entered_combat_on_map` | `who` | foe has entered combat aside from this combat on the current map |
| `hit_by_area_special` | `who` | foe has been hit by an area-of-effect Special on the current turn |
| `special_hits` | `who`, `op`, `value` | unit deals damage to 2 or more foes at the same time using a Special |
| `special_before_combat` | `who` | unit's Special triggered before this combat or is ready at start of combat |
| `feud_triggers` | `who` | the Feud effect triggers on foe |
| `engaged` | `who` | unit is engaged |
| `special_cooldown_max` | `who`, `minus` | unit's Special cooldown count is at its maximum value - 1 |
| `special_triggered_this_turn` | `who` | unit's Special triggered on the current turn |
| `ally_initiates` | `within`, `or_partner` (wherever it is) or `status` | support partner or ally within 3 spaces of unit initiates combat |
| `ally_fights` | `within` | an ally within 3 spaces of unit enters into combat |
| `ally_on_map` | `status` or `entered_combat`, `include`, `negated` | allies with the 【Bonded】 effect active are on the map |
| `area_special_triggered` | `who` | unit's area-of-effect Special triggered |
| `can_counter` | `who` | foe can counter |
| `target_exists` | `target`, `negated` | there is only one ally with the highest HP among … |
| `first_combat_of_turn` without `who` and `by` | | it is unit's first combat in player phase or enemy phase |
| `first_combat_of_turn` with `negated` | | it is neither the first combat initiated by unit nor the first one initiated by foe |
| `special_accelerated` | `who` | the maximum cooldown of the Special is reduced |
| `same_range` | | both fighters have the same Range |
| `foe_attacks_first_in_phase` | | a foe attacks unit before any combat of the phase |
| `defeated` | `who` | foe was defeated in the combat |
| `near_ally` with `square` or `status` | | an ally within 5 rows and 5 columns; an ally with this effect |
| `hp_percent` with `who: "owner"` | `at` | HP of the unit which has the skill, for an effect on its allies |
| `penalties_neutralized` | `who`, `stats`, `negated` | no effect neutralizes penalties to foe's Atk |
| `cooldown` | `who`, `op`, `value` | foe's Special cooldown count ≤ 1 |
| `spaces_moved` with `who: "initiator"` | `op`, `value` | number of spaces from start position to end position of whoever initiated combat ≥ 2 |
| `first_special` | `who`, `negated` | the first time Special triggers during the current combat (`negated`: the second or subsequent times) |
| `special_named` | `who`, `names` | unit's Special is Glowing Ember, Bonfire, or Ignis |
| `cardinal` | `who`, `negated` | foe is in a cardinal direction of unit |
| `allies_defeated` | `op`, `value` | at least one ally has been defeated |
| `entered_combat_this_phase` | `who`, `negated` | unit has not entered combat during the current phase |
| `near_ally` with `other_than` | | an ally other than dragon or beast allies |
| `has_effective` | `who`, `against`, `negated` | foe does not have "effective against dragons" |
| `aether_raids_attack` | `season` (none: any) | deployed in Aether Raids offense during Light season |
| `aether_raids_defense` | `season` or `seasons` (none: any), `negated` | defending in Aether Raids during Dark or Chaos season |
| `near_trap` | `who`, `within` | unit is within 2 spaces of a trap in Aether Raids, whatever its state |
| `rally_bonus_active` with `negated` | `who` | a bonus granted by a skill like Rally or Hone is not active on foe |
| `player_controlled` | `who` | when under player's control |
| `survived` with `special` | `who` | unit was saved by this Special (Miracle) during this combat |
| `special_named` with `Miracle` | `who`, `names` | unit is equipped with Miracle |
| `assist_equipped` with `kinds: ["exclusive"]` | `who`, `negated` | unit is not equipped with a character-specific Assist skill |
| `initiates` with `negated` | `who` | the foe of an area is attacked, whoever attacks it |
| `stat_compare` with `at: "after_stat_changes"` | | unit's Spd > foe's Spd during combat, once the other changes of stats are known |

A clause or an effect with `except` (a condition) is not executed when this one is met: "excluding when unit's Savior
effect triggers". `only_if` is one more condition, read in a note: "triggers only when unit's Range = 1". `as_special`: the
damage reductions count as those of a Special. A Value with `treated_as` (`if`, `value`) is replaced when its condition is met.

`who` is a Target (below). `count` is a Count expression.

## Targets

| Type | Fields | Text |
| --- | --- | --- |
| `unit`, `foe`, `target` | | unit, foe, target of an assist |
| `allies` / `foes` | `within`, `of` | allies within 2 spaces of unit |
| `area` | `shape`, `size`, `center` | foes in cardinal directions, 3 rows or 3 columns |
| `nearest` | `side`, `of` | closest foes, nearest allies |
| `ally` / `allies` with `highest` | `highest` (stats), `within`, `at` (`start_of_battle`) | allies with the highest Atk; those with the same stat are all concerned |
| `ally` with `only_one` | `highest` (`hp`), `within`, `same_title`, `or_status`, `acted`, `or_unit` | the ally with the highest HP among those who have already acted, otherwise unit; several with the same HP: nobody |
| `support_partner` | `within`, `include` | unit and any support partner within 3 spaces of unit |
| `partner_or_ally` | `within`, `rows`, `include`, `otherwise` (`highest`, `at`, `within`, `only_one`; empty: any ally) | certain target ally: support partner if it is on the team, otherwise the ally with the highest Def |
| `and` | `items` | unit and target |
| (any area) | `square`, `rows`, `columns` | within 5 rows and 5 columns centered on unit; within 3 rows or 3 columns |
| (any area) | `rectangle` (`rows`, `columns`) | within 5 rows and 3 columns centered on unit: both limits together |
| (any area) | `or_partner` with `weapons` | support partner, magic, or staff allies |
| (any area) | `refresher` | a beast ally that can equip Sing or Dance |
| (any area) | `move`, `status` | infantry allies (a name or a list of names), allies with 【Bonded】 |
| (any area) | `hp` (`op`, `value`: a percentage) | allies on map with HP ≥ 50% |
| (any area) | `closest_to_foes`, `acted_this_turn` | allies with the fewest spaces to a foe; allies which have already acted |
| (any area) | `or` (`status` or `hp`) | allies in the area, or anywhere with 【Bonded】 or HP ≥ 50% |
| (any area) | `or.support_partner`, `engaged`, `range`, `yet_to_act` | also support partner; engaged allies; allies with Range = 1; foes who have yet to act |
| (any area) | `cooldown_from_max` | those whose Special cooldown count is at its maximum value - n |
| (any area) | `filter` (`stat`, `op`, and `value` or `plus`; `max_hp`) | allies with Atk ≥ 55; allies with max HP < unit's max HP |
| (any area) | `without`, `classes` | allies without 【Coax】; staff and flying allies |
| (any area) | `filter.than` (`max_hp`) | foes with HP < unit's max HP |
| (any area) | `bonus_effects` | foes with ≥ n Bonus effects, excluding stat bonuses |
| (any area) | `most_bonus_effects` | the foe with the most Bonus effects, excluding stat bonuses |
| (any area) | `lowest` (stats), `by_range` | the foes with the lowest Def, for each Range |
| (any area) | `savior_skill` | foes equipped with a skill that can trigger Savior |
| (any area) | `savior_skill` with `savior_status` | allies equipped with a skill that can trigger Savior, or granted the Savior effect; `include` adds unit whatever its skills |
| (any area) | `or.support_pair` | also allies in a support-partner pair |
| `foes` with `canto_within` | | foes that trigger Canto within n spaces of unit |
| (any area) | `most_damaged` | the ally that has been dealt the most damage |
| (any area) | `lowest`, `splash` | the foes with the lowest Spd and the foes within 2 spaces of them |
| (any area) | `other_than` (weapons or movement types) | allies other than dragon or beast allies |
| (any area) | `total_bonuses`, `special_ready` | whose bonuses add up to at least this; whose Special is ready |
| (any area) | `lowest` with `first_with` | the ally with the lowest HP, among those with a Penalty when there are some |
| (any area) | `mythic` | Mythic Hero allies |
| `target_ally` with `without_ranged_cavalry` | | target ally other than cavalry with Range = 2 |
| (any area) | `stat_penalties` | foes with a stat penalty |
| (any area) | `attack_special`, `cooldown_up_to` | foes whose attack can trigger their Special, with a cooldown count ≤ n |
| (any area) | `alone` | foes who are not adjacent to another foe |
| `foes` with `of: another_foe` | `within`, `filter` | foes adjacent to another foe |
| (any area) | `without_target` | foes within n spaces, excluding target |
| (any area) | `weapons` with `or_effective` | dragon allies and allies that have "effective against dragons" |
| `nearest_foes` | `of: unit_and_target`, `splash`, `splash_savior_skill` | nearest foes to unit and to target ally, and foes within 2 spaces of them (only those with a Savior skill) |
| (any area) | `highest` with `splash` | the foes with the highest Atk, and those within n spaces of them |
| `structures` | `kind` (`defensive`), `side` (`own`, `foe`) | the defensive structures of a team in Aether Raids, without the destroyed ones |
| (any area) | `closest_to` (`bottom_of_map`) | allies closest to the bottom of the map |
| `foes` with `fighting: "unit"` | | the foes of unit in its combats: who gets the skill of a `gain` |
| `pair_up_cohort` with `range` | | Pair Up cohort, only with this Range |
| `owner` | | the unit which has the skill, in an effect on its allies |
| `foes` with `special_area` | | foes within range of unit's Special |
| `combat_target` | | in a group of foes: the unit in combat with this foe |
| `where` | `base`, `if` | foes … with Res < unit's Res |

## Effects

Each effect has a `type`, its fields and an optional `who` (default: the clause `for`).

**Stats**

| Type | Fields |
| --- | --- |
| `bonus` | `stats`, `value` (Value) — visible buffs |
| `penalty` | `stats`, `value` — visible debuffs |
| `stat_change` | `stats`, `value` — in-combat change, not a bonus |
| `permanent_stats` | `stats`, `value` — passive stats (Atk+3) |
| `neutralize` | `what` (`bonuses`, `penalties`, `effective`, `follow_up_blockers`…), `stats` |
| `neutralize` `follow_up_preventions`, `counter_preventions` | what prevents the follow-up attacks (the counterattacks) of both units |
| `neutralize` `foe_non_special_damage_reduction` with `strikes: "follow_up"` | only for unit's follow-up attacks |
| `bonus_doubler`, `penalty_reverse` | |

**Damage**

| Type | Fields |
| --- | --- |
| `extra_damage` | `value`, `per` (`attack`, `first_attack`, `special`) |
| `damage` with `on: "first_follow_up"` | `value`: only for unit's first follow-up attack |
| `damage` with `on: "potent_follow"` or `"area_special"` | `value`: only for Potent Follow, or for the area-of-effect Special |
| `damage` with `on: "first"` | `value`: only for the first attack |
| `attack_with` | `stat`, `percent`: used instead of Atk when the Special triggers |
| `special_reduction_uses` | `times`: the damage reductions of the Special which work once per combat work this often (a number or `unlimited`) |
| `next_attack_damage` | `value`, `ignores_reduction`: for the next attack of unit after its Special triggered on an attack of the foe |
| `special_block` | `value`: the damage-reducing Special of unit reduces this much more |
| `next_attack_damage`, `damage_reduction` with `after: "own_special"` | for the next attack of unit (of foe) after unit's own Special |
| `special_twice` | `value`: this Special triggers twice, then reduces this much more |
| `weaken_own_reduction` | `percent`: this part of unit's own non-Special reductions is lost |
| `prevent_special_on_hit` | `strikes` (none: all): the attack which triggers unit's Special prevents the foe's |
| `staff_full_damage` | the damage of a staff is calculated like other weapons |
| `survive` | unit is left with 1 HP; with the condition `would_die`. Whether it is a Special comes from the category of the skill |
| `least_damage` | `value`: an attack deals at least this much |
| `invulnerable` | `who`: its damage taken is 0 |
| `defeated_only_by` | `by` (`allied_armies`): the only attacks which can leave unit with 0 HP |
| `damage`, `damage_reduction` with `who: "foe"` | it is the foe which deals this damage, or takes this much less |
| `disable_priority_change` with `who: "unit"` | only unit's own skills are disabled |
| `triangle_color` | `who`, `color`, `of`, `against`: unit of the color `of` counts as `color` in the weapon triangle against a foe which counts as `against`, not for the other effects |
| `minimum_damage` | `foe_hp_minus`, `on` (`first`, `all`): before reductions, an attack deals at least foe's HP minus this |
| `pierce_damage_reduction` | `percent` (a number or a Value): this part of the foe's non-Special reductions is ignored |
| `damage_reduction` | `percent` or `value`, `from` (display); `strikes` (`all`, `first`, `second_of_first`, `follow_up`, `second_onward`, `next`, `adjacent`, `none`), `special` (only the foe's Specials), `aoe` (also area-of-effect Specials); without `strikes`, not understood; `both_strikes` with `first`: the text says that the first attack of "attacks twice" means its two strikes, otherwise only the first one; `consecutive`: the percentage for the attacks foe makes without a counterattack in between |
| `true_damage` / `fixed_damage` | `value` |
| `precombat_damage` | `value`, `who` |
| `heal` | `value`, `when` |
| `hp_loss` | `value` |

**Combat flow**

| Type | Fields |
| --- | --- |
| `follow_up` | `mode` (`guaranteed`, `prevented`) |
| `potent_follow` | `percent` |
| `reflect_damage` | `strikes` (`first`, `all`): the next attack of unit deals the damage reduced from these attacks; with `percent`, this part of their damage before reductions |
| `stat_percent` | `stats`, `percent`: weapon-triangle boosts |
| `follow_up_threshold` | `who`, `value`: change of the Spd difference necessary for a follow-up |
| `counter` | `mode` (`any_range`, `prevented`) |
| `vantage`, `desperation`, `brave` | |
| `foe_vantage` | foe can counterattack before unit's first attack |
| `foe_desperation` | foe can make a follow-up attack before unit's next attack |
| `full_potent_follow` | a Potent Follow which triggers is raised to 100% |
| `cooldown_count` | `value`, `before`: an attack, or "each of unit's attacks" |
| `cooldown_count` with `after: "first_special"` | `value`: after the first Special of unit in the combat |
| `cooldown_count` with `after: "first_special"` and `uses_per: "turn"` | the same, once per turn |
| `special_charge` | `value`, `per` (`attack`, `foe_attack`), `who` |
| `special_charge_inhibit` | `value` |
| `effective` | `against` |
| `damage_cap` | `value`, `on` (`first`, `follow_up`; default every attack): the most an attack can deal |
| `damage_scale` | `who`, `percent`: damage from the attacks of `who` calculated at X% |
| `damage_taken` | `who`, `value`: `who` suffers more damage from attacks |
| `precombat_heal` | `value`: restored as combat begins; `max_percent`: at most this part of the maximum HP, plus the damage dealt as combat begins |
| `disable_ally_skills`, `disable_foe_skills_outside_combat` | `color`: only the foes of this color |
| `disable_defensive_terrain`, `disable_support`, `disable_staff_full_damage` | for both units in this combat; the last one for foe only |
| `dodge` | `percent_of` (`stat_difference`) |

**Map**

| Type | Fields |
| --- | --- |
| `status` | `status` (keyword id: Guard, Exposure, Null Follow-Up…), `who`, `scope` |
| `movement` | `value` |
| `warp` | `within` of an ally, itself within `ally_within` and of `move` type; `of: "support_partner"`: only this ally, or one with the status `or_status`; `after` (`combat`, `assist`): only an ally which did one of them this turn; `of: "space"`: around the spaces within `space_within` with one of `space_with` (`ally`, `vein`, `defensive`, `difficult`) |
| `warp` with `ally_hp` (`op`, `value`) | only near an ally with HP ≤ n% |
| `warp_to_foe` with `at: "unit_range"` | the nearest spaces from which unit reaches the foe |
| `additional_heal` | `value`, `target`: added to what the Assist restores |
| `drop_item` | `item`: left on the map by unit when it is defeated |
| `reset_weapon_uses` | `limits` (`two_turns`, `once_per_map`): the effects of unit's weapon with these limits can trigger again |
| `neutralize` with `what: "other_another_actions"` | the other skills of unit which give it another action after combat, or after it acts |
| `guidance` | allies (of `move` type) within `ally_within` (none: anywhere) can move to a space `within` of unit |
| `move_away` | `who`, `value`: moved away from the other fighter after combat |
| `follow` | foe takes the space unit leaves with the `move_away` of the same clause |
| `swap_spaces` | `with` (`foe`, `support_partner`) |
| `cadenza` | `area`, `per_turn` (uses), `repeats` (again after a Cadenza in the area), `shared` (uses of the whole team), `only` (`fought`): another attack after combat. `area` is around `of` (`unit`, `target`): `within`, `range_plus` (attack range + n), `square`, `cardinal`, `special` (the one of the area-of-effect Special) |
| `disable_foe_savior`, `disable_savior`, `prevent_savior` | nobody protects foe; unit protects nobody; nobody protects unit |
| `great_talent` | `stats`, `value`, `max`, `max_allies` (limit for allies, when it differs) |
| `warp_to_foe` | `at` this distance of a foe itself within `foe_within`, or of those which have entered combat (`only: "fought"`): the nearest of these spaces |
| `canto_guidance` | `within`, `ally_within`, `status`: with Canto, allies with this status go near unit, even further than their Canto |
| `status_uses` | `status`, `times`: what this status of the foes gives can be used so many times per turn |
| `turn_limit` | `value`: turns added to the limit of the map |
| `reset_cooldown` | `target`: the Special cooldown goes back to its maximum, after the other changes |
| `weakness` | `who`, `weapons`: blue tomes are effective against unit; or `against`: skills "effective against dragons" are |
| `cancel_affinity` | `who`, `reverse`: the weapon-triangle boosts granted by the skills of this side do nothing, or the opposite. `neutralize` `triangle_adept` is for both units |
| `destroy_structure` | `structure`: a name, `nearest offensive` or `offensive in same column` |
| `disarm_trap` | `traps` (`Bolt`, `Heavy`), `max_level` (none: any): when the unit ends its movement on one |
| `reduce_trap_condition` | `trap` (`Hex`), `hp`: less HP needed to stay free, `stacks` with the other skills |
| `warp_unobstructed` | the warps of unit ignore the skills which prevent them |
| `obstruct` | `who`, `within`, `range` (only foes with this Range) |
| `prevent_warp` | `within`, `range` |
| `difficult_terrain` | `who`, and `within` or `diagonal` |
| `pass` | |
| `canto` | `kind`, `value` |
| `bonuses_to_penalties` | `target`: its bonuses become penalties |
| `copy_bonuses` | `from` (`unit`, `foe_with_most`, or `map`: every other unit), `target`: gets their Bonus effects, without the stats |
| `copy_bonuses` with `with_stats`, `without` | also the stat bonuses; the names of the effects which are not given |
| `extended_status` | `status`, `within`: for the player's team, this status works within this many spaces |
| `neutralize_extra_movement` | the "unit can move 1 extra space" effect of the skill, taken back by 【Stall】 |
| `inflict_highest` | `value`, `count`, `atk_handicap`, `target`: penalty on the `count` highest stats of each target, Atk compared with `atk_handicap` less |
| `copy_penalties` | `from` (`unit`), `target`: gets its Penalty effects |
| `protect_action` | `target`: the skills of the foe cannot end its action |
| `canto_refresh` | unit can use Sing or Dance with Canto |
| `remove_status` | `status`, `target`: neutralizes this status |
| `protect_bonuses` | `target`: its bonuses cannot be neutralized at the start of a phase or by a Duo Skill |
| `end_action` | `target` (none: unit) |
| `remove_vein` | `of`: the Divine Vein under unit |
| `immune` | `statuses` (`Penalty`: all of them, stat penalties included), `target`: they cannot be inflicted |
| `additional_bonus` | `value`, `max`, `target`: added to each bonus already there, after the start-of-turn skills |
| `destroy_ice` | `rows`: the ice of the enemy team around unit is destroyed |
| `disable_statuses` | `who`, `statuses`: these statuses stay on the unit and do nothing |
| `not_counted` | `who`, `statuses`: the effects which count the allies with these statuses do not count the unit |
| `removed_together` | `statuses`: neutralized with the status which has this effect |
| `disable_own_skills_in_ally_combat` | the skills of unit do nothing in the combats of its allies |
| `cancel_attack` | the attack of the foe does not take place, its action is over |
| `neutralize` with `what: "foe_foresight_snare"` | the attacks of unit cannot be cancelled |
| `no_damage_outside_combat` | `who` |
| `approached_by_foes` | `within`: foes in this area can warp to the nearest spaces from which they reach unit |
| `copy_bonuses` with an object as `from` | the bonuses of all the units of this target |
| `prevent_bonus_theft` | `who`: its bonuses cannot be given to foes |
| `keep_stat_penalties` | `who`: its stat penalties stay after its action, until the status ends |
| `eased_canto_control` | `range_1`, `range_2`: spaces left by Canto Control |
| `cooldown_reset`, `refresh` | |

**Assists**

`assist_move` has a `kind`: `reposition`, `push` (with `spaces`), `pivot`, `draw_back` and `follow` (its second half);
Swap is `swap`. The other types only found in Assist skills: `swap_hp`, `rehabilitate` (with `min`), `lose_restored_hp`,
`penalties_to_bonuses`. The formula `{ "hp_restored": "target" }` is the HP the skill restored.

The targets around both units have `of: "unit_and_target"`, and `include: "unit_and_target"` when both have the effect. The
area is the one after movement; `target` is the other unit, whoever used the Assist.

How the skill counts is a note or a rule: `sing_or_dance`, `counts_as_rally`, `counts_as_movement_when_moved`,
`no_special_charge`, `rally_without_special_charge`.

**Duo and Harmonized Skills**

The player triggers them: their sentences have no `timing`. `{ "usable_if": <condition> }` is a sentence of its own:
"May be used only if …". Types mostly found there: `duo_reset` (can be used again; timings `start_of_every_third_turn`,
`start_of_odd_turns`…), `re_enable_canto`, `end_action`, `move_adjacent_allies_across`, `reset_once_per_turn` (`of`:
`special`), and `neutralize` with `what`: `penalty_effects` or `bonus_effects` (`count`, `statuses_only`).

`those foes`, `those allies` and `that ally` have the target of the effect before them, when it is known.

**Divine Veins**

`apply_vein` has `vein` (`Stone`), `turns`, `area` and the spaces it leaves out: `exclude` (`foes`, `destructible`,
`warp_spaces`) and `exclude_vein`. An area has a center `of` (`unit`, `foe`, `target`, `unit_and_ally`, `nearest_foes`, with `lowest`:
only those with the lowest Def or Res) and one shape: `within`, `at` (exactly this distance), `square`, `cross`, `line` (with
the number of `rows`, across the direction of the attack), `diagonal`. With `and_of`, the spaces are also `at` this distance
of these targets.

The definition of a vein, in the glossary, starts with `{ "space": "allies" | "foes" }`: whom the space concerns. In the
rest, `unit` is on the team which applied the vein, and the unit on the space is `unit` (`allies`) or `foe` (`foes`).
Types only found there: `impassable`, `allies_can_enter`, `ally_hit_first`, `becomes_vein` (once destroyed).

An item of `grant` or `inflict` can be an effect without a name (`grants "foe cannot make a follow-up attack"`):
`{ "type": "effect", "effect": <its text>, "body": [<clause>, ...] }`, a status with its own definition.

An effect can have its own `uses`: `additional action granted once per turn only` is not about the other ones.

In a clause `for` a group, `unit_or_ally` and `ally` are the member of the group, and a condition with `who: "owner"` is
about the unit which has the skill.

`uses` and `uses_per` tell how often a clause works: `combat`, `turn`, `map` (for the whole team), `three_turns` (not
again for 2 turns after triggering), `four_turns` (not again for 3 turns), `phase` (once in the player phase, once in the enemy phase), `map_turn` (once per
turn for the whole team) or `map_phase` (once in the player phase, once in the enemy phase, for the whole team).

The turns of phrase of only one or two skills are in `description/uniques.rb`: it rewrites them like those of the others.

Keyword statuses (`【Bonus】`, `【Penalty】` effects such as Gravity, Panic, Exposure) are ids with their own
definition, listed once in a status table; the glossary of the description fills it.

`neutralize` with `what: "new_penalties"` (`stats`, `statuses`) stops the penalties which would take effect at the same
moment. `damage` with `aoe` also counts for a Special triggered before combat.

"If unit can transform, transformation effects gain ... as a trigger condition" is one more `transform` at the start of
turn, with this condition: it does nothing for a unit which does not use a beast weapon.

A sentence `{ "gain": <target>, "skill": [<sentence>, ...] }` gives other units a skill, written from their point of view.

**Styles**

`{ "style": <name>, "kind": <keyword>, "if": <condition>, "body": [<sentence>, ...] }` holds everything between the two
lines of a Style, active only while it is used. `kind` is `Style`, `Arcane Style`, `Range+ Style` or `Range+ Arcane Style`:
the rules common to the last two are in their definition, in the glossary.

- Where the unit attacks from: `attack_range` (`range`, and `arcane_range` with an arcane weapon), `attack_area` (`within`,
  `rows`: 3 rows or 3 columns), `assist_area` for an Assist, `style_range` (the Range the unit needs).
- `style_counter`: who counterattacks besides the foes with the Range of the attack: armored foes with a Range (`armored`:
  a number, `any`, or `unit`: the one of its weapon).
- `style_bulwark`: the Bulwark foes stop the unit `within` this distance (`range`: the one of the Style).
- During the combat: `no_damage`, `counts_as_color`, `triangle_advantage` and `triangle_stage` (`moves`).
- `prevent_area_special`, and `reset_style`: the Style can be used again.
- Rules: `style_no_move`, `style_no_structures`, `style_no_canto_remaining`, `no_movement_effects`, `style_once_per_turn`,
  `style_not_on_turn_1`, `style_cooldown_2_turns`, `style_cooldown_2_turns_if_action` (only when it gives another action),
  `style_uses_effect` (it takes one use of the effect of `uses_left`),
  `style_disabled_by_others`, `style_ends_status`.

Conditions only found there: `own_weapon` (equipped with their character-specific weapon) and `style_unique` (no other ally
has the same Style). A target can `exclude` the `target` of the Assist and the `refreshers` (allies with Sing or Dance).

## Values

A value is a number, `X`, `Y` or `Z` (with `negative` when the text writes `-X`), or an amount:

```json
{ "expr": "number of foes within 2 spaces of unit × 3, + 5", "max": 14,
  "formula": { "sum": [ { "product": [ { "count": { "who": "foes", "within": 2 } }, 3 ] }, 5 ] } }
```

- `expr` is for display. `formula` is there only when the whole expression is understood; the engine reads nothing else.
- `max` and `min` are the limits; `aoe` means that the amount also counts for a Special triggered before combat.
- A variable is lent to the next sentence of its paragraph, and a limit can depend on a condition (`if foe's Range = 2, max
  60%; otherwise, max 40%`): two cases with the same amount.
- `variables` on a clause defines `X`, `Y`, `Z`: `cases` in order, each with a `value` and an `if`, a `for` or nothing
  (the default). With `count`, the `if` of a case compares that count. "Based on the number of times unit has been
  enhanced using Dragonflowers (one or more times grants +6, zero times grants +4)" is a bonus of `X` too.

Nodes of a formula, besides numbers:

| Node | Fields | Text |
| --- | --- | --- |
| `sum`, `product`, `greatest` | list of nodes | `+`, `-` (a product by -1), `×`, the greater of |
| `least` | list of nodes | the lesser of |
| `percent` | `term` | 20% of … |
| `variable` | | X, Y, Z |
| `stat` | `of`, `at` (`start_of_combat`, `current`) | unit's Spd at start of combat |
| `difference` | stat, or `compared`: the stats of the condition; `at`; `min`: 0 when the foe has more | difference between Def stats |
| `count` | target | number of allies within 2 spaces |
| `statuses` | `of` (list) or `among` (target) | number of Bonus effects active on unit, excluding stat bonuses |
| `total` | `of` (list) or `among` (target, highest unit), `stat` or `stats` (their sum) | total bonuses on unit |
| `highest` | `of` (`target_ally`) | highest bonus on target ally, among its four stats |
| `each` | `of` (`changed`: whose stats change; `owner`: the unit which has the skill) or `among` | current bonus on each of unit's stats |
| `spaces_moved` | `unit`, `initiator` | number of spaces from start position to end position of … |
| `max_cooldown`, `cooldown` | who | unit's max Special cooldown count value |
| `damage_reduced` | `special` | damage reduced by the Special which has just triggered |
| `combats` | `phase` | number of combats of all units this phase, before this one |
| `great_talent` | list of stats, or `each` (the stat being changed); `of` or `among` | Atk 【Great Talent】 of unit; with `among`, the highest value of these units |
| `distance` | `foe` | distance from unit to foe |
| `dragonflowers` | who | number of times unit has been enhanced using Dragonflowers |
| `titles` | target | number of distinct game titles among allies |
| `damage_taken` | who, `at` (`start_of_combat`) | (total) damage dealt to unit: what is missing from its HP (ＨＰ減少量 in Japanese), not only the damage of this combat |
| `strikes` | who | number of times unit has attacked in the current combat (`+ 1` when it includes the current attack) |
| `quotient` | term, number | X ÷ 3 |
| `turn` | | number of turns |
| `max_hp` | who, `at` (`start_of_battle`) | foe's max HP |
| `ally_advantage` | target | the highest value of the changed stat among these allies, minus unit's |
| `ally_stat` | target | the changed stat of the nearest ally; the highest one of several |
| `foes_defeated` | `phase` | number of foes defeated by unit's team on the current turn |
| `status_types` | list of kinds | number of types of Bonus and Penalty effects active on both teams |

## Notes

The parenthesis groups of the text, as `{ "type": ..., "text": ... }`. The engine reads the `type`, never the `text`,
which is there for display.

| `type` | meaning |
|---|---|
| `excluding_aoe` | the effect does not count for area-of-effect Specials |
| `excluding_ranged_cavalry` | not on cavalry allies with Range = 2 |
| `even_if_defeated` | applied even if the HP of the unit reaches 0 |
| `after_movements` | judged where the units are once the movements after the combat are over |
| `not_if_defeated_without_special` | not if the unit is defeated without having triggered its Special |
| `not_while_style_restricted` | not while the Style cannot be used again |
| `other_canto` | any Canto triggers it, except the one of this Special |
| `used_up_despite_hp` | a saving effect which another one uses up too, even when the HP of the unit does not meet its own condition |
| `used_without_follow_up` | a limited effect which counts as used even if the foe does not make a follow-up attack |
| `non_special` | a reduction of a Special which does not count as one of a Special |
| `no_stack_precombat_damage` | does not add up with the other damage dealt as combat begins |
| `only_if_can_attack` | only if the unit can attack in the combat |
| `after_special_combat` | the effect comes after a combat in which the Special triggered |
| `no_stack`, `excludes_unit`, `sing_or_dance`... | see `NOTES` in `description.rb` and `assists.rb`; without a `text` |
| `reminder` | nothing to do: each part is an explanation, a rule which the game applies to every effect of this kind, or already set on the node (`uses`, `variables`, `max`...), which is checked; see `reminders.rb` |
| `text` | not understood: the engine does not execute the effect |

A sentence which only explains is `{ "rule": "reminder", "text": ... }`, and `{ "rule": "text", ... }` if it is not
understood. Add a phrase to `reminders.rb` only if an engine which does not read it still gives the right result.

## Engine contract

Inputs: two teams of up to 4 or 5 units (hero, merges, flowers, rarity, skills, blessings), positions on a map, the
turn and phase, and the attacker and defender.

The engine runs the phases in game order:

1. `turn_start` and `enemy_phase_start` effects, then the visible bonuses and penalties they leave.
2. `combat_start`: conditions on stats as shown, HP before combat.
3. `combat`: in-combat stats, neutralizations, then the attack sequence (vantage, desperation, follow-ups,
   specials), applying `per_attack` effects.
4. `after_combat`: heal, damage, statuses.

The game resolves some orders that the text does not state (for example neutralizations before bonuses, or the order
of special charge changes). These rules are written in the engine, once, and documented there.

## Coverage

Two numbers measure the progress:

- sentences fully understood (the renderer's need);
- **skills executable** (the engine's need): every clause of the skill typed.

At the time of writing: 74.8% of the 12,379 distinct sentences; 6,219 of the 10,152 skills fully understood; 91.8% of
the numbers read in the text are found in the records.

Formulas also have `{ "level": "unit" }`, `{ "stats_reached": [<stats>], "plus": 5 }` (the number of unit's stats at most
5 below those of the foe) and `{ "greatest": [{ "each": "bonus", "of": "unit" }, ...] }`, compared stat by stat;
`{ "conditions": [...] }` (how many are met), `{ "nth_lowest_hp": 2, "among": <area> }` (0 without so many units) and
`{ "move_types": true, "among": <area> }` (different movement types).

"The following effects will occur based on …: if ≥ 1, …; if ≥ 4, …" becomes one sentence per tier, each with the
conditions of the whole. A clause `after_combat` keeps `scope: "combat"` on its effects which only exist during combat.
