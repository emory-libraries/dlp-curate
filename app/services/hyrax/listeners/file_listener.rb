# frozen_string_literal: true
# [Hyrax-override-v5.2.0] L#35 Characterizes only the original (preservation master) file, as
#   Hyrax does, but also creates derivatives from a FileSet's preferred intermediate or
#   service file, since Curate uses those for derivatives when present.

module Hyrax
  module Listeners
    ##
    # Listens for events related to Files ({Valkyrie::StorageAdapter::File})
    class FileListener
      ##
      # Called when 'file.characterized' event is published;
      # allows post-characterization handling, like derivatives generation.
      #
      # @param [Dry::Events::Event] event
      # @return [void]
      def on_file_characterized(event)
        file_set = event[:file_set]

        case file_set
        when ActiveFedora::Base # ActiveFedora
          CreateDerivativesJob
            .perform_later(file_set, event[:file_id], event[:path_hint])
        else
          ValkyrieCreateDerivativesJob
            .perform_later(file_set.id.to_s, event[:file_id])
        end
      end

      ##
      # Emory Alteration
      # Called when 'file.uploaded' event is published
      # @param [Dry::Events::Event] event
      # @return [void]
      def on_file_uploaded(event)
        metadata = event[:metadata]
        # As with AF works, only the preservation master (original) file is characterized; the
        # other files of a FileSet are derivatives of it. Characterizing it also creates the
        # FileSet's derivatives when the original is its preferred file.
        return ValkyrieCharacterizationJob.perform_later(metadata.id.to_s) if metadata&.original_file?

        # Otherwise derivatives come from the preferred intermediate or service file only;
        # CurateValkyrieIngestJob flags the other files with skip_derivatives.
        return if event.payload[:skip_derivatives] || !curate_preferred_derivative_files.include?(metadata&.pcdm_use&.first)

        file_set = Hyrax.query_service.find_by(id: metadata.file_set_id)

        case file_set
        when ActiveFedora::Base # ActiveFedora
          CreateDerivativesJob
            .perform_later(file_set, metadata.id.to_s, metadata.file_identifier.to_s)
        else
          ValkyrieCreateDerivativesJob
            .perform_later(file_set.id.to_s, metadata.id.to_s)
        end
      end
      # End of Emory Alteration

      private

        def curate_preferred_derivative_files
          [Hyrax::FileMetadata::Use::INTERMEDIATE_FILE, Hyrax::FileMetadata::Use::SERVICE_FILE]
        end
    end
  end
end
