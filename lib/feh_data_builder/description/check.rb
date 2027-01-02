# frozen_string_literal: true

module FehDataBuilder
  module Description
    # Compare the numbers read in a description with the fields of the skill record.
    #
    # Stat changes are looked up in the stat-shaped fields (`combat_buffs`, `skill_params`...),
    # HP thresholds in the parameters of the skill limits. A refined weapon also looks in the record of
    # its base weapon (`refine_base`), which holds the effects it keeps, and in the one of the effect it adds
    # (`refine_id`). A number found nowhere points to a misreading, or to a description that does not match the data.
    #
    # => { 'checked' => 4, 'found' => 3, 'missing' => [{ 'stats' => ['atk'], 'value' => 6 }] }
    module Check
      STAT_FIELDS = %w[stats combat_buffs skill_params skill_params2 skill_params3 class_params refine_stats].freeze

      module_function

      def call(parsed, *records)
        result = { 'checked' => 0, 'found' => 0, 'missing' => [] }
        records = records.compact
        each_node(parsed['body']) do |node|
          numbers(node).each do |number, finder|
            result['checked'] += 1
            records.any? { |record| finder.call(record) } ? result['found'] += 1 : result['missing'] << number
          end
        end
        result
      end

      # => [[number, ->(skill) { found? }], ...]
      def numbers(node)
        case node['type']
        when 'grant', 'inflict' then item_numbers(node['items'])
        when 'stats' then [[node, ->(skill) { stat_found?(skill, node['stats'], node['value']) }]]
        when 'hp_percent' then [[node, ->(skill) { limit_found?(skill, node['value']) }]]
        else []
        end
      end

      def item_numbers(items)
        items.select { |item| item['stats'] && item['value'].is_a?(Integer) }
             .map { |item| [item, ->(skill) { stat_found?(skill, item['stats'], item['value'].abs) }] }
      end

      def stat_found?(skill, stats, value)
        STAT_FIELDS.any? do |field|
          skill[field].is_a?(Hash) && stats.all? { |stat| skill[field][stat].to_i.abs == value }
        end
      end

      def limit_found?(skill, value)
        (1..3).any? { |index| Array(skill["limit#{index}_params"]).include?(value) }
      end

      def each_node(node, &)
        case node
        when Array then node.each { |child| each_node(child, &) }
        when Hash
          yield node
          node.each_value { |child| each_node(child, &) }
        end
      end
    end
  end
end
