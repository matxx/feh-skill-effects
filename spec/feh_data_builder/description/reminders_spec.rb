# frozen_string_literal: true

RSpec.describe FehDataBuilder::Description::Reminders do
  def type(text, **node)
    described_class.call('notes' => [text], **node.transform_keys(&:to_s))['notes'].first['type']
  end

  it 'types an explanation, and keeps its text' do
    parsed = described_class.call('notes' => [{ 'type' => 'text', 'text' => 'rounded down' }])
    expect(parsed['notes']).to eq([{ 'type' => 'reminder', 'text' => 'rounded down' }])
  end

  it 'reads the notes of any case, with or without a full stop' do
    expect(type('Does not stack. Rounded down.')).to eq('reminder')
  end

  it 'leaves a note with a part which is not understood' do
    notes = ['rounded down; except on a Tuesday',
             'this effect has priority over other similar effects; does not trigger if unit is adjacent to an ally',
             'Using this skill has no effect on Special cooldown charge. Grants another action to unit',]
    expect(notes.map { |note| type(note) }).to all(eq('text'))
  end

  it 'reads what is set on the node only when it is' do
    expect([type('once per turn'), type('once per turn', uses: 1, uses_per: 'turn'),
            type('once per turn', uses: 2, uses_per: 'combat'),]).to eq(%w[text reminder text])
  end

  it 'compares a limit with the one of the amount' do
    expect([{}, { value: { 'max' => 5 } }, { percent: { 'max' => 60 } }].map { |node| type('max 60%', **node) })
      .to eq(%w[text text reminder])
  end

  it 'reads the limit of a sentence on its last effect' do
    limited = { 'value' => { 'max' => 15 } }
    also = [{ 'effects' => [{}] }]
    nodes = [{ effects: [{}, limited] }, { effects: [limited, {}] }, { effects: [limited], also: }]
    expect(nodes.map { |node| type('max 15', **node) }).to eq(%w[reminder text text])
  end

  # [the last type of note, for a whole description]
  def parsed_type(text) = FehDataBuilder::Description.parse(text).to_s.scan(/"type" => "(text|reminder)"/).last&.first

  it 'reads the definition of a variable with its limits and its cases' do
    notes = ['X = number of allies within 2 spaces × 2; max 6',
             'X = 20% of Spd; if unit initiates combat, max 60%; otherwise, max 40%',]
    expect(notes.map { |note| parsed_type("Unit deals +X damage during combat (#{note}).") }).to all(eq('reminder'))
  end

  it 'leaves what is not stored because the node already has something else' do
    notes = ['(twice per combat; once per turn)', '(twice per combat). (Once per turn.)',
             "(excluding when unit's Savior effect triggers) (excluding when foe's Savior effect triggers)",
             "(excluding when unit's Savior effect triggers). (Excluding when foe's Savior effect triggers.)",]
    expect(notes.map { |note| parsed_type("Unit deals +7 damage during combat #{note}") }).to all(eq('text'))
  end

  it 'compares the conditions, whatever their case' do
    aoe = { 'type' => 'aoe_special', 'who' => 'unit', 'negated' => true }
    melee = { 'type' => 'range', 'who' => 'unit', 'range' => 1 }
    note = "Does not trigger when equipped with an area-of-effect Special; triggers only when unit's Range = 1"
    expect([aoe, melee, { 'all' => [melee, aoe] }].map { |only_if| type(note, only_if:) }).to eq(%w[text text reminder])
  end

  it 'leaves a part which is only read in part' do
    notes = ['Remaining damage is then reduced further by 7',
             'counts as if damage reduction is from a Special and does not trigger if unit is adjacent to an ally',]
    texts = notes.map { |note| "Reduces damage from foe's attacks by 40% during combat (#{note})." }
    expect(texts.map { |text| parsed_type(text) }).to all(eq('text'))
  end

  it 'finds the limit of an additional action in each clause' do
    text = 'Grants Atk+6 to unit for 1 turn, and also, grants another action to unit ' \
           '(Additional action granted once per turn only).'
    expect(parsed_type(text)).to eq('reminder')
  end

  it 'leaves a definition with a restriction which is not read' do
    text = 'Unit deals +X damage during combat (X = number of allies (excluding cavalry allies)).'
    expect(FehDataBuilder::Description.parse(text).dig('body', 0, 0, 'notes', 0, 'type')).to eq('text')
  end

  it 'leaves the excluded spaces which are not all read' do
    vein = "Applies【Divine Vein (Stone)】to unit's space and spaces within 2 spaces of unit for 1 turn"
    notes = ['excluding spaces occupied by a foe', 'excluding spaces occupied by a foe or an ally']
    expect(notes.map { |note| parsed_type("#{vein} (#{note}).") }).to eq(%w[reminder text])
  end

  it 'leaves a definition which is not read' do
    note = 'X = number of allies; calculates Y based on number of allies adjacent to unit: 0 allies grants +10'
    text = "Unit deals +X damage and reduces damage from foe's attacks by Y during combat (#{note})."
    expect(parsed_type(text)).to eq('text')
  end

  it 'leaves the limits of cases which are not set' do
    note = "if foe's Range = 2, max 60; otherwise, max 40"
    expect(parsed_type("Unit deals damage = 20% of unit's Spd during combat (#{note}).")).to eq('text')
  end

  it 'compares the limit of a case with the definition it completes' do
    note = 'X = 20% of Spd; if unit initiates combat, max 60%; otherwise, max 40%'
    other = { 'cases' => [{ 'value' => { 'max' => 60 } }, { 'value' => { 'max' => 40 } }] }
    read = ->(text) { FehDataBuilder::Description::NoteData.variables(text) }
    nodes = [read.call(note), read.call(note.sub('if unit', 'if foe')), { 'Y' => other, 'Z' => other }]
    expect(nodes.map { |variables| type(note, variables:) }).to eq(%w[reminder text text])
  end

  it 'does not read the limits of cases without a definition' do
    other = { 'X' => { 'cases' => [], 'max' => 60 }, 'Y' => { 'cases' => [], 'max' => 40 } }
    expect(type("if foe's Range = 2, max 60; otherwise, max 40", variables: other)).to eq('text')
  end

  it 'keeps as text an example followed by something else, which can be a limit' do
    expect([type('example: 5 Atk'), type('example: 5 Atk; once per turn')]).to eq(%w[reminder text])
  end

  it 'leaves the notes which have another type' do
    note = { 'type' => 'excluding_aoe', 'text' => 'excluding area-of-effect Specials' }
    expect(described_class.call('notes' => [note])['notes']).to eq([note])
  end

  it 'types the sentences which only explain' do
    rules = ['While unit lives and uses a bow, unit gets 1.5x SP', 'Unit cannot move, use Style, or attack structures']
    expect(rules.map { |text| described_class.call('rule' => 'text', 'text' => text)['rule'] }).to eq(%w[reminder text])
  end

  it 'keeps the definition of a variable in the short description' do
    parsed = FehDataBuilder::Description.parse('Unit deals +X damage during combat (X = number of allies × 2; max 6).')
    expect(FehDataBuilder::Description::Renderer.render(parsed)).to include('number of allies × 2')
  end
end
