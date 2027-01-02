# frozen_string_literal: true

RSpec.describe FehDataBuilder::Export do
  def skill(id, text: nil, **fields)
    messages["MSID_H_#{id}"] = text
    { 'id_tag' => "SID_#{id}", 'desc_id' => "MSID_H_#{id}", 'refine_base' => nil, 'refine_id' => nil,
      **fields.transform_keys(&:to_s), }
  end

  def messages = @messages ||= {}

  def export(*skills) = described_class.new(instance_double(FehDataBuilder::Assets, messages:, skills:))

  let(:penalty) { 'Inflicts Atk/Def-5 on foe during combat.' }
  let(:added) { skill('SwordR', text: penalty, combat_buffs: { 'atk' => -5, 'def' => -5 }) }

  def refined(id, text: nil, **) = skill(id, text:, refine_base: 'SID_Sword', **)

  def rows(*skills) = export(*skills).skills.to_h { |row| [row['id'], row] }

  describe 'a weapon refined for an effect' do
    subject(:sword) { rows(refined('Sword_A', text: 'Grants Atk+3.', refine_id: 'SID_SwordR'), added)['SID_Sword_A'] }

    it 'has the effect of the refine, which is in another record' do
      alone = ['Grants Atk+3.', penalty].flat_map { |text| FehDataBuilder::Description.parse(text)['body'] }
      expect(sword['effects']['body']).to eq(alone)
    end

    it 'has both texts' do
      expect(sword['description']).to eq("Grants Atk+3.\n\n#{penalty}")
    end

    it 'finds the numbers of the refine in its record' do
      expect(sword['check']['missing'].map { |number| number['value'] }).to eq([3])
    end
  end

  it 'adds nothing to a weapon refined for stats' do
    effects = rows(skill('Sword', text: 'Grants Atk+3.'), refined('Sword_ATK', text: 'Grants Atk+3.'), added)
              .transform_values { |row| row['effects'] }
    expect(effects['SID_Sword_ATK']).to eq(effects['SID_Sword'])
  end

  it 'keeps the definitions of both' do
    texts = %w[Alpha Beta].map { |name| "Grants【#{name}】to unit.\n\n【#{name}】\nGrants Atk+5 to unit during combat." }
    skills = [refined('Sword_A', text: texts.first, refine_id: 'SID_R'), skill('R', text: texts.last)]
    expect(rows(*skills)['SID_Sword_A']['effects']['glossary'].keys).to eq(%w[Alpha Beta])
  end

  it 'has the effect of a weapon which had none' do
    both = export(skill('Sword'), refined('Sword_A', refine_id: 'SID_SwordR'), added)
    expect([both.skills.map { |row| row['id'] }, both.plain]).to eq([%w[SID_Sword_A SID_SwordR], ['SID_Sword']])
  end
end
