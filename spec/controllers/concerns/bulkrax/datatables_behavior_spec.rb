# frozen_string_literal: true
require 'rails_helper'

# Runs the table searches against the MySQL test database: Bulkrax's CAST(... AS text) is
# PostgreSQL syntax and failed on MySQL, which DataTables reported as an Ajax error.
RSpec.describe Bulkrax::DatatablesBehavior, :clean do
  subject(:table) do
    table_class = Class.new do
      include Bulkrax::DatatablesBehavior
      attr_accessor :params
    end
    table_class.new.tap { |t| t.params = ActionController::Parameters.new('search' => { 'value' => search }) }
  end
  let(:search) { 'JessePeel' }
  let(:user) { FactoryBot.create(:user) }
  let!(:peel_importer) { create_importer('Jesse Peel slides') }
  let!(:other_importer) { create_importer('Langmuir postcards') }

  def create_importer(name)
    Bulkrax::Importer.create!(name:, admin_set_id: 'admin_set/default', parser_klass: 'Bulkrax::CsvParser', user:)
  end

  describe '#importer_table_search' do
    let(:search) { 'jesse peel' }

    it 'finds importers by name, ignoring case' do
      expect(Bulkrax::Importer.where(table.importer_table_search)).to contain_exactly(peel_importer)
    end

    it 'finds importers by id' do
      table.params = ActionController::Parameters.new('search' => { 'value' => other_importer.id.to_s })

      expect(Bulkrax::Importer.where(table.importer_table_search)).to include(other_importer)
    end
  end

  describe '#entry_table_search' do
    let!(:peel_entry) { Bulkrax::CsvEntry.create!(importerexporter: peel_importer, identifier: 'JessePeel_B041_I009') }

    before { Bulkrax::CsvEntry.create!(importerexporter: other_importer, identifier: 'Langmuir_001') }

    it 'finds entries by identifier, ignoring case' do
      expect(Bulkrax::Entry.where(table.entry_table_search)).to contain_exactly(peel_entry)
    end
  end

  describe '#exporter_table_search' do
    let(:search) { 'peel' }

    it 'runs on MySQL' do
      expect { Bulkrax::Exporter.where(table.exporter_table_search).to_a }.not_to raise_error
    end
  end

  it 'searches nothing without a search value' do
    table.params = ActionController::Parameters.new({})

    expect(table.importer_table_search).to be false
  end
end
