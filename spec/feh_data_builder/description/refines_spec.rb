# frozen_string_literal: true

RSpec.describe FehDataBuilder::Description::Refines do
  def sentences(text)
    parsed = FehDataBuilder::Description.parse(text)
    expect(parsed.fetch('unknown', {})).to be_empty
    parsed['body'].flatten
  end

  let(:pierce) do
    'Grants Atk/Spd/Def/Res+5 to unit, neutralizes effects that guarantee foe\'s follow-up attacks and effects that ' \
      "prevent unit's follow-up attacks, and if it is unit's first combat initiated by foe or first combat initiated " \
      "by unit that turn, reduces the percentage of foe's non-Special \"reduce damage by X%\" skills by 80% during " \
      'combat, otherwise, by 40% (excluding area-of-effect Specials).'
  end
  let(:club) do
    'If unit is within 3 spaces of an ally, grants Atk/Spd/Def/Res+4 to unit during combat, when unit deals damage ' \
      'to foe during combat, restores 7 HP to unit (triggers even if 0 damage is dealt), reduces damage from ' \
      "foe's first attack by 40% during combat, and unit's next attack deals damage = total damage reduced from " \
      "foe's first attack (by any source, including other skills). Resets at end of combat."
  end

  it 'keeps 5 rows and 3 columns as both limits together' do
    text = 'Grants Atk/Res+4 to allies within 5 rows and 3 columns centered on unit during their combat.'
    target = sentences(text).first['effects'].first['target']
    expect(target).to eq('who' => 'allies', 'rectangle' => { 'rows' => 5, 'columns' => 3 })
  end

  it 'applies one percentage or the other, never both' do
    conditions = sentences(pierce).first['also'].map { |clause| clause['if']['negated'] }
    expect(conditions).to eq([nil, true])
  end

  it 'makes only the healing depend on the damage dealt' do
    clause = sentences(club).first['also'].first
    expect(clause['effects'].map { |effect| effect['type'] }).to eq(['heal'])
  end

  it 'reads one stat or the other' do
    text = "If foe's Def or Res ≥ 35 at start of combat, grants Atk/Spd+5 to unit during combat."
    stats = sentences(text).first['if']['any'].map { |atom| atom['stat'] }
    expect(stats).to eq(%w[def res])
  end

  it 'reads an immunity to every penalty' do
    effect = sentences('Unit cannot be inflicted with any 【Penalty】.').first['effects'].first
    expect(effect).to eq('type' => 'immune', 'statuses' => ['Penalty'], 'target' => { 'who' => 'unit' })
  end

  describe 'what a weapon adds once refined' do
    def formula(expr) = FehDataBuilder::Description::Formula.parse(expr)

    {
      'highest bonus on allies within 2 spaces' =>
        { 'each' => 'bonus', 'among' => { 'who' => 'allies', 'within' => 2 } },
      "75% of total bonuses on unit's Def and Res" =>
        { 'percent' => 75, 'term' => { 'total' => 'bonus', 'of' => ['unit'], 'stats' => %w[def res] } },
      'damage dealt to unit as of start of combat × 2, + 5' =>
        { 'sum' => [{ 'product' => [{ 'damage_taken' => 'unit', 'at' => 'start_of_combat' }, 2] }, 5] },
      "15% of unit's Def during combat" => { 'percent' => 15, 'term' => { 'stat' => 'def', 'of' => 'unit' } },
      'total penalties on the foe within 2 spaces of target (including target) who has the highest total penalties' =>
        { 'total' => 'penalty',
          'among' => { 'who' => 'foes', 'within' => 2, 'of' => 'target', 'include' => 'target' }, },
      # all of them but those which are at most the ones of the foe
      "number of unit's max HP/Atk/Spd/Def/Res stats that are greater than foe's stats at start of combat" =>
        { 'sum' => [5, { 'product' => [{ 'stats_reached' => %w[hp atk spd def res], 'plus' => 0 }, -1] }] },
    }.each do |expr, expected|
      it("reads `#{expr}`") { expect(formula(expr)).to eq(expected) }
    end

    it 'counts the target among the foes around it' do
      effect = sentences("Inflicts penalty on foe's Atk/Spd/Res during combat = 5 + number of foes within 3 spaces " \
                         'of target (including target).').first['effects'].first
      count = { 'who' => 'foes', 'within' => 3, 'of' => 'target', 'include' => 'target' }
      expect([effect.dig('items', 0, 'value', 'formula'), effect['notes']])
        .to eq([{ 'sum' => [5, { 'count' => count }] }, nil])
    end

    it 'reads the limit of the last amount in the next sentence' do
      text = 'Unit deals damage = number of allies within 3 spaces × 5. (Excluding area-of-effect Specials; max 15.)'
      expect(sentences(text).first['effects'].last['value']).to include('max' => 15)
    end

    it 'reads a table of penalties', :aggregate_failures do
      found = sentences('Inflicts Spd/Res-X on foes within 3 spaces of unit during combat. (Calculates X based on ' \
                        'number of allies within 3 spaces of unit: 0 allies inflicts -0; ≥1 allies inflicts -2.)')
      cases = found.first.dig('variables', 'X', 'cases').map { |row| [*row['if'].values, row.dig('value', 'formula')] }
      expect(cases).to eq([['=', 0, 0], ['≥', 1, 2]])
      expect(found.last['notes'].first['type']).to eq('reminder')
    end

    it 'names the unit with the weapon in the combat of another one' do
      found = sentences('Inflicts Atk/Spd/Def/Res-X on foes within 3 spaces of unit during combat (X = the greater ' \
                        "of unit's current bonus or foe's current penalty on each stat).").first
      greatest = [{ 'each' => 'bonus', 'of' => 'owner' }, { 'each' => 'penalty', 'of' => 'foe' }]
      expect([found['for'], found.dig('variables', 'X', 'cases', 0, 'value', 'formula')])
        .to eq([{ 'who' => 'foes', 'within' => 3 }, { 'greatest' => greatest }])
    end

    it 'tells which saving effect is used up with the others' do
      text = "If foe would reduce unit's HP to 0 during combat, unit survives with 1 HP (once per turn; when any " \
             'other such effect triggers, this effect will trigger too, regardless of its HP conditional).'
      types = sentences(text).first['notes'].map { |note| note['type'] }
      expect(types).to contain_exactly('reminder', 'used_up_despite_hp')
    end
  end
end
