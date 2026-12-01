# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Hyrax::Listeners::FileListener do
  subject(:listener) { described_class.new }
  let(:event) { Dry::Events::Event.new('file.uploaded', metadata:, skip_derivatives:) }
  let(:skip_derivatives) { false }
  let(:file_set) { FileSetResource.new(id: Valkyrie::ID.new('fs-1')) }
  let(:metadata) do
    Hyrax::FileMetadata.new(id: Valkyrie::ID.new('fm-1'), file_set_id: file_set.id, pcdm_use: [pcdm_use], file_identifier:)
  end
  let(:file_identifier) { Valkyrie::ID.new('fedora://fs-1/intermediate') }

  before do
    allow(ValkyrieCharacterizationJob).to receive(:perform_later)
    allow(ValkyrieCreateDerivativesJob).to receive(:perform_later)
    allow(Hyrax.query_service).to receive(:find_by).with(id: file_set.id).and_return(file_set)
  end

  describe '#on_file_uploaded' do
    context 'with a preservation master file' do
      let(:pcdm_use) { Hyrax::FileMetadata::Use::ORIGINAL_FILE }

      it 'characterizes it, which creates its derivatives when it is the preferred file' do
        listener.on_file_uploaded(event)

        expect(ValkyrieCharacterizationJob).to have_received(:perform_later).with('fm-1')
        expect(ValkyrieCreateDerivativesJob).not_to have_received(:perform_later)
      end

      context 'when an intermediate or service file is preferred for derivatives' do
        let(:skip_derivatives) { true }

        it 'still characterizes it' do
          listener.on_file_uploaded(event)

          expect(ValkyrieCharacterizationJob).to have_received(:perform_later).with('fm-1')
        end
      end
    end

    [Hyrax::FileMetadata::Use::INTERMEDIATE_FILE, Hyrax::FileMetadata::Use::SERVICE_FILE].each do |use|
      context "with the preferred #{use.to_s.split('#').last}" do
        let(:pcdm_use) { use }

        it 'creates derivatives from it without characterizing it' do
          listener.on_file_uploaded(event)

          expect(ValkyrieCreateDerivativesJob).to have_received(:perform_later).with('fs-1', 'fm-1')
          expect(ValkyrieCharacterizationJob).not_to have_received(:perform_later)
        end
      end
    end

    context 'with an intermediate file when the service file is preferred' do
      let(:pcdm_use) { Hyrax::FileMetadata::Use::INTERMEDIATE_FILE }
      let(:skip_derivatives) { true }

      it 'neither characterizes it nor creates derivatives from it' do
        listener.on_file_uploaded(event)

        expect(ValkyrieCharacterizationJob).not_to have_received(:perform_later)
        expect(ValkyrieCreateDerivativesJob).not_to have_received(:perform_later)
      end
    end

    [Hyrax::FileMetadata::Use::TRANSCRIPT, Hyrax::FileMetadata::Use::EXTRACTED_TEXT].each do |use|
      context "with a #{use.to_s.split('#').last} file" do
        let(:pcdm_use) { use }

        it 'neither characterizes it nor creates derivatives from it' do
          listener.on_file_uploaded(event)

          expect(ValkyrieCharacterizationJob).not_to have_received(:perform_later)
          expect(ValkyrieCreateDerivativesJob).not_to have_received(:perform_later)
        end
      end
    end

    context 'with a derivative saved to the derivatives storage' do
      let(:pcdm_use) { Hyrax::FileMetadata::Use::THUMBNAIL_IMAGE }
      let(:file_identifier) do
        Valkyrie::ID.new("disk://#{Hyrax.config.derivatives_storage_adapter.base_path}/fs-1-thumbnail.jpeg")
      end

      it 'neither characterizes it nor creates derivatives from it' do
        listener.on_file_uploaded(event)

        expect(ValkyrieCharacterizationJob).not_to have_received(:perform_later)
        expect(ValkyrieCreateDerivativesJob).not_to have_received(:perform_later)
      end
    end

    context 'when the upload does not say whether to skip derivatives' do
      let(:event) { Dry::Events::Event.new('file.uploaded', metadata:) }
      let(:pcdm_use) { Hyrax::FileMetadata::Use::ORIGINAL_FILE }

      it 'characterizes the original, as for a new version' do
        listener.on_file_uploaded(event)

        expect(ValkyrieCharacterizationJob).to have_received(:perform_later).with('fm-1')
      end
    end
  end
end
