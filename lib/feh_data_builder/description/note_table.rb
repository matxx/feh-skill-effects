# frozen_string_literal: true

module FehDataBuilder
  module Description
    # A note that gives the values of a variable as a table.
    module NoteTable
      # `calculates X based on number of allies adjacent to unit: 0 allies grants +10; 1 ally grants +8; ...`, or `inflicts -2` for a penalty of X
      TABLE = /\Acalculates (?<name>[XYZ]) based on (?:the )?number of (?<what>[^:]+): (?<rows>[^.]+)/i
      TABLE_ROW = /\A(?<op>[≥≤])?(?<n>\d+)(?: [a-z ]+?)? (?:grants \+|inflicts -)(?<value>\d+)\z/

      module_function

      # => { 'X' => { 'count' => { 'who' => 'allies', 'within' => 1 }, 'cases' => [{ 'if' => { 'op' => '=', 'value' => 0 },
      #    'value' => 10 }, ...] } }; the condition compares the count
      def read(text)
        match = TABLE.match(text)
        rows = match[:rows].split('; ').map { |row| TABLE_ROW.match(row.strip) }
        return {} if rows.any?(&:nil?)

        { match[:name] => { 'count' => Targets.parse(match[:what]), 'cases' => rows.map { |row| row_case(row) } } }
      end

      def row_case(row)
        { 'if' => { 'op' => row[:op] || '=', 'value' => row[:n].to_i },
          'value' => { 'expr' => row[:value], 'formula' => row[:value].to_i }, }
      end
    end
  end
end
