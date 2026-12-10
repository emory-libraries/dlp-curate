# frozen_string_literal: true

Rails.application.config.to_prepare do
  ValkyrieCreateDerivativesJob.class_eval do
    include Sidekiq::Throttled::Job

    sidekiq_throttle(
      # Never allow more than 4 simultaneous jobs hitting Fedora at once
      concurrency: { limit: 4 },
      # Optional: cap at 30 jobs per minute
      threshold:   { limit: 30, period: 1.minute }
    )
  end

  ValkyrieCharacterizationJob.class_eval do
    include Sidekiq::Throttled::Job

    sidekiq_throttle(
      # Never allow more than 4 simultaneous jobs hitting Fedora at once
      concurrency: { limit: 4 },
      # Optional: cap at 30 jobs per minute
      threshold:   { limit: 30, period: 1.minute }
    )
  end

  FileSetAttachedEventJob.class_eval do
    include Sidekiq::Throttled::Job

    sidekiq_throttle(
      # Never allow more than 4 simultaneous jobs hitting Fedora at once
      concurrency: { limit: 4 },
      # Optional: cap at 30 jobs per minute
      threshold:   { limit: 30, period: 1.minute }
    )
  end
end
