# frozen_string_literal: true

# Bulkrax's DenormalizeStatusMessage, AddLastImportedAtToBulkraxImporters and
# AddNextImportAtToBulkraxImporters migrations added these columns without filling
# them for importers and exporters that had already run, so the importers table showed
# them as Pending and could not sort them by Last Run. Entries are left to
# `rake bulkrax:update_status_messages`, since there can be very many of them.
class BackfillBulkraxImporterRunDatesAndStatuses < ActiveRecord::Migration[6.1]
  def up
    Bulkrax::Importer.find_each do |importer|
      importer.update_columns(last_imported_at: importer.importer_runs.order(:id).last&.created_at, # rubocop:disable Rails/SkipsModelValidations
                              next_import_at:   importer.next_import_at,
                              **latest_status_columns(importer))
    end

    Bulkrax::Exporter.find_each do |exporter|
      exporter.update_columns(latest_status_columns(exporter)) # rubocop:disable Rails/SkipsModelValidations
    end
  end

  def down
    # The backfilled values are what Bulkrax would have recorded; nothing to undo.
  end

  private

    def latest_status_columns(record)
      status = Bulkrax::Status.where(statusable_type: record.class.name, statusable_id: record.id).order(:id).last
      status ? { status_message: status.status_message, error_class: status.error_class } : {}
    end
end
