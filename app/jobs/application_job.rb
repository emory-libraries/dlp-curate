# frozen_string_literal: true

class ApplicationJob < ActiveJob::Base
  retry_on ActiveFedora::ObjectNotFoundError,
           Valkyrie::Persistence::ObjectNotFoundError,
           Faraday::TimeoutError,
           Faraday::ConnectionFailed,
           Faraday::ServerError,
           Ldp::HttpError,
           Ldp::Conflict,
           wait:     ->(executions) { (executions**4) + rand(5..30) },
           attempts: 6 do |job, exception|
    Rails.logger.error(
      "[Fedora Overload] #{job.class.name} (#{job.job_id}) failed after 6 attempts: #{exception.class}"
    )
  end
end
