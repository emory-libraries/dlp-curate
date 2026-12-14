# frozen_string_literal: true
require 'rails_helper'
require Rails.root.join('db', 'migrate', '20261214120000_backfill_bulkrax_importer_run_dates_and_statuses')

RSpec.describe BackfillBulkraxImporterRunDatesAndStatuses, :clean do
  let(:user) { FactoryBot.create(:user) }
  let(:importer) { Bulkrax::Importer.create!(name: 'Jesse Peel slides', admin_set_id: 'admin_set/default', parser_klass: 'Bulkrax::CsvParser', user:) }
  let!(:run) { Bulkrax::ImporterRun.create!(importer:) }
  let(:untouched_importer) { Bulkrax::Importer.create!(name: 'Never run', admin_set_id: 'admin_set/default', parser_klass: 'Bulkrax::CsvParser', user:) }

  before do
    Bulkrax::Status.create!(statusable: importer, runnable: run, status_message: 'Complete')
    # As left for importers that ran before Bulkrax added these columns.
    importer.update_columns(status_message: 'Pending', last_imported_at: nil) # rubocop:disable Rails/SkipsModelValidations
    untouched_importer
  end

  it "fills the importer's Last Run date and status from its last run" do
    described_class.new.up

    importer.reload
    expect(importer.read_attribute(:last_imported_at)).to be_within(1.second).of(run.created_at)
    expect(importer.status_message).to eq 'Complete'
  end

  it 'leaves importers that never ran as they are' do
    described_class.new.up

    expect(untouched_importer.reload.status_message).to eq 'Pending'
    expect(untouched_importer.read_attribute(:last_imported_at)).to be_nil
  end
end
