# frozen_string_literal: true
# rubocop:disable Metrics/BlockLength
require 'faraday/retry'

# Frigg setup adapted from hyku
if Hyrax.config.valkyrie_transition?
  Rails.application.config.after_initialize do
    [ # List AF work models
      CurateGenericWork
    ].each do |klass|
      Wings::ModelRegistry.register("#{klass}Resource".constantize, klass)
      # we register itself so we can pre-translate the class in Frigg instead of having to translate in each query_service
      Wings::ModelRegistry.register(klass, klass)
    end
    Wings::ModelRegistry.register(Collection, Collection)
    Wings::ModelRegistry.register(CollectionResource, Collection)
    Wings::ModelRegistry.register(AdminSet, AdminSet)
    Wings::ModelRegistry.register(AdminSetResource, AdminSet)
    Wings::ModelRegistry.register(FileSet, FileSet)
    Wings::ModelRegistry.register(Hyrax::FileSet, FileSet)
    Wings::ModelRegistry.register(FileSetResource, FileSet)
    Wings::ModelRegistry.register(Hydra::PCDM::File, Hydra::PCDM::File)
    Wings::ModelRegistry.register(Hyrax::FileMetadata, Hydra::PCDM::File)
    Wings::ModelRegistry.register(PreservationEventResource, PreservationEvent)
    Wings::ModelRegistry.register(PreservationEvent, PreservationEvent)
    Wings::ModelRegistry.register(PreservationWorkflowResource, PreservationWorkflow)
    Wings::ModelRegistry.register(PreservationWorkflow, PreservationWorkflow)

    fedora_url = ENV.fetch('FEDORA6_URL') { "http://localhost:8985/fcrepo/rest" }
    fedora_connection = Hyrax.config.fedora_connection_builder.call(fedora_url)

    fedora_connection.options.timeout = 60      # Total read timeout (seconds)
    fedora_connection.options.open_timeout = 10 # Connection establishment timeout

    # Insert Faraday::Retry at the top of the middleware stack
    fedora_connection.builder.insert(
      0,
      Faraday::Retry::Middleware,
      max:                 2,
      interval:            0.5,
      interval_randomness: 0.5,
      backoff_factor:      2,
      methods:             Faraday::Retry::Middleware::IDEMPOTENT_METHODS + [:post, :patch],
      exceptions:          Faraday::Retry::Middleware::DEFAULT_EXCEPTIONS + [
        Faraday::ConnectionFailed,
        Faraday::ServerError
      ],
      retry_statuses:      [429, 500, 502, 503, 504]
    )

    Valkyrie::MetadataAdapter.register(
      Frigg::MetadataAdapter.new(
        connection:     ::Ldp::Client.new(fedora_connection),
        base_path:      ENV.fetch('FEDORA_BASE_PATH', Rails.env).gsub(/^\/|\/$/, ''),
        schema:         Valkyrie::Persistence::Fedora::PermissiveSchema.new(Hyrax::SimpleSchemaLoader.new.permissive_schema_for_valkrie_adapter),
        fedora_version: 6
      ), :frigg
    )
    Valkyrie.config.metadata_adapter = :frigg
    Hyrax.config.query_index_from_valkyrie = true
    Hyrax.config.index_adapter = :solr_index
    Valkyrie.config.storage_adapter  = :fedora_storage
    Valkyrie.config.indexing_adapter = :solr_index

    # load all the sql based custom queries
    [
      Hyrax::CustomQueries::Navigators::CollectionMembers,
      Hyrax::CustomQueries::Navigators::ChildCollectionsNavigator,
      Hyrax::CustomQueries::Navigators::ParentCollectionsNavigator,
      Hyrax::CustomQueries::Navigators::ChildFileSetsNavigator,
      Hyrax::CustomQueries::Navigators::ChildWorksNavigator,
      Hyrax::CustomQueries::Navigators::FindFiles,
      Hyrax::CustomQueries::FindAccessControl,
      Hyrax::CustomQueries::FindCollectionsByType,
      Hyrax::CustomQueries::FindFileMetadata,
      Hyrax::CustomQueries::FindIdsByModel,
      Hyrax::CustomQueries::FindManyByAlternateIds,
      Hyrax::CustomQueries::FindModelsByAccess,
      Hyrax::CustomQueries::FindCountBy,
      Hyrax::CustomQueries::FindByDateRange,
      Hyrax::CustomQueries::Navigators::ParentWorkNavigator,
      Curate::CustomQueries::FindBySourceIdentifier,
      Curate::CustomQueries::FindByEmoryPersistentId,
      Curate::CustomQueries::FindAllObjectsWithAlternateIdsPresent,
      Curate::CustomQueries::FindParentWorks,
      Curate::CustomQueries::FindFiles
    ].each do |handler|
      Hyrax.query_service.services[0].custom_queries.register_query_handler(handler)
    end

    # Register find_by_model_and_property_value with find_single_or_nil strategy so
    # Frigg's composite dispatch returns nil (not ObjectNotFoundError) when not found.
    Goddess::CustomQueryContainer.known_custom_queries_and_their_strategies[:find_by_property_value] = :find_single_or_nil
    Goddess::CustomQueryContainer.known_custom_queries_and_their_strategies[:find_by_emory_persistent_id] = :find_single_or_nil
    Goddess::CustomQueryContainer.known_custom_queries_and_their_strategies[:find_all_objects_with_alternate_ids_present] = :find_multiple
    Goddess::CustomQueryContainer.known_custom_queries_and_their_strategies[:find_parent_works] = :find_multiple
  end

  Rails.application.config.to_prepare do
    Valkyrie.config.resource_class_resolver = lambda do |resource_klass_name|
      # TODO: Can we use some kind of lookup.
      klass_name = resource_klass_name.gsub(/^Wings\((.+)\)$/, '\1')
      klass_name = klass_name.gsub(/Resource$/, '')
      if %w[
        CurateGenericWork
      ].include?(klass_name)
        "#{klass_name}Resource".constantize
      elsif 'Collection' == klass_name
        CollectionResource
      elsif 'AdminSet' == klass_name
        AdminSetResource
        # Without this mapping, we'll see cases of Postgres Valkyrie adapter attempting to write to
        # Fedora.  Yeah!
      elsif 'Hydra::AccessControl' == klass_name
        Hyrax::AccessControl
      elsif 'FileSet' == klass_name
        FileSetResource
      elsif 'Hydra::AccessControls::Embargo' == klass_name
        Hyrax::Embargo
      elsif 'Hydra::AccessControls::Lease' == klass_name
        Hyrax::Lease
      elsif 'Hydra::PCDM::File' == klass_name
        Hyrax::FileMetadata
      elsif 'PreservationEvent' == klass_name
        PreservationEventResource
      elsif 'PreservationWorkflow' == klass_name
        PreservationWorkflowResource
      else
        klass_name.constantize
      end
    end

    Bulkrax.config.default_work_type = FileSetResource
    Bulkrax.config.collection_model_class = CollectionResource
    Bulkrax.config.file_model_class = FileSetResource
  end
  # rubocop:enable Metrics/BlockLength
end

# Register app-specific custom queries on the Wings adapter so they are
# available in both Frigg (valkyrie_transition) and Wings-only (test) modes.
Rails.application.config.after_initialize do
  [Curate::CustomQueries::FindParentWorks].each do |handler|
    Hyrax.query_service.custom_queries.register_query_handler(handler)
  rescue StandardError
    nil
  end
end
