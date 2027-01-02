# frozen_string_literal: true

RSpec.describe FehDataBuilder::Description::NoteLimits do
  def body(text) = FehDataBuilder::Description.parse(text)['body'].flatten

  it 'sets the limit before the definition of X on the amount, not on X' do
    sentence = body('Unit deals +X damage during combat (max 15; X = number of allies within 2 spaces × 5).').first
    expect([sentence['effects'].first['value'], sentence['variables']['X']])
      .to match([{ 'expr' => 'X', 'formula' => { 'variable' => 'X' }, 'max' => 15 }, hash_excluding('max')])
  end

  it 'gives to each case of X its own limit' do
    note = 'if unit initiates combat, X = number of allies within 2 spaces × 25; max 75; ' \
           'otherwise, X = number of allies within 2 spaces × 15; max 45'
    variable = body("Unit deals +X damage during combat (#{note}).").first['variables']['X']
    expect([variable['max'], *variable['cases'].map { |entry| entry['value']['max'] }]).to eq([nil, 75, 45])
  end

  it 'reads the value of a case which ends a sentence' do
    sentence = body('Unit deals +X damage during combat. (X = number of allies within 2 spaces; max 3; ' \
                    'if unit initiates combat, value is treated as 3.)').first
    expect(sentence['variables']['X']['cases'].first['value']['formula']).to eq(3)
  end

  it 'reads the maximum bonus of a sentence of its own' do
    text = "If unit's Res > foe's Res, grants bonus to Atk/Spd/Def/Res = 50% of difference between stats. " \
           '(Maximum bonus of +8 to each stat.) Unit transforms (otherwise, unit reverts).'
    expect(body(text).first['effects'].first['items'].first['value']['max']).to eq(8)
  end

  it 'gives the limit of uses to the sentence before, not to the next one' do
    survive, _note, dagger = body("If foe would reduce unit's HP to 0, unit survives with 1 HP. (Once per combat.) " \
                                  'Effect:【Dagger 7】')
    expect([survive['uses_per'], dagger.key?('uses')]).to eq(['combat', false])
  end

  it 'does the same inside a skill given to others' do
    skill = body('Allies within 2 spaces of unit gain: "Unit deals +7 damage during combat. (Once per combat.) ' \
                 'Grants Atk+6 to unit for 1 turn."').first['skill']
    expect([skill.first['uses_per'], skill.last['effects'].first['type']]).to eq(%w[combat grant])
  end

  it 'reads a limit of uses whatever its case' do
    expect(body('Unit deals +7 damage during combat (Once per Combat).').first['uses_per']).to eq('combat')
  end

  it 'reads a limit of turns whatever its case' do
    clause = body('Unit deals +7 damage during combat (Not again for 3 turns after triggering).').first
    expect(clause['uses_per']).to eq('four_turns')
  end

  it 'counts the target when a nested note tells it' do
    text = 'Unit deals +X damage during combat (X = number of allies within 3 spaces of unit + number of foes within ' \
           '3 spaces of target (including target); max 16).'
    formula = body(text).first['variables']['X']['cases'].first['value']['formula']
    expect(formula['sum'].last['count']['include']).to eq('target')
  end

  it 'counts the target when it is told after the limit' do
    text = 'Unit deals +X damage during combat (X = number of foes within 3 spaces of target, ' \
           'max 3 (including target)).'
    value = body(text).first['variables']['X']['cases'].first['value']
    expect([value['max'], value.dig('formula', 'count', 'include')]).to eq([3, 'target'])
  end

  it 'gives each of three cases its own limit' do
    variable = body("Unit deals +X damage during combat (if unit's HP ≥ 75%, X = number of allies × 25; max 75; " \
                    "if unit's HP ≥ 25%, X = number of allies × 15; max 45; " \
                    'otherwise, X = number of allies × 10; max 25).')
               .first['variables']['X']
    expect([variable['max'], *variable['cases'].map { |entry| entry['value']['max'] }]).to eq([nil, 75, 45, 25])
  end

  it 'does not limit the other effects of a sentence when only one of them is' do
    first = body('Grants another action to unit and grants Atk+6 to unit for 1 turn. ' \
                 '(Additional action granted once per turn only.)').first
    expect([first, *first['effects']].map { |node| node['uses_per'] }).to eq([nil, 'turn', nil])
  end

  it 'keeps the limit which comes before the rule of Sing and Dance' do
    limit = 'Effects that can trigger on turn 2 onward will not trigger again for 3 turns after triggering'
    clauses = body('Grants another action to target ally. If used on turn 2 onward, grants another action to unit. ' \
                   "(#{limit}. Cannot target an ally with Sing or Dance. This skill treated as Sing or Dance.)")
    expect(clauses[0..1].map { |clause| clause['uses_per'] }).to eq([nil, 'four_turns'])
  end

  it 'gives the exception of the second of two notes to the sentence, not to the first note' do
    exception = "(excluding when unit's Savior effect triggers)"
    clause = body("Unit deals +7 damage during combat. (rounded down.) #{exception}.").first
    expect(clause['except']).to eq('type' => 'savior', 'who' => 'unit')
  end

  it 'gives a condition of its own to the sentence before' do
    clause = body("Unit deals +7 damage during combat. (triggers only when unit's Range = 1).").first
    expect(clause['only_if']).to eq('type' => 'range', 'who' => 'unit', 'range' => 1)
  end
end
